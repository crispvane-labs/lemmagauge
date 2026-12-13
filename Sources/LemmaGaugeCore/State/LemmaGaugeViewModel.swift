import Foundation
import Observation

/// Main-actor observable state driving LemmaGauge's two menu bar widgets and single main window.
@MainActor
@Observable
public final class LemmaGaugeViewModel {
    public private(set) var sourceText: String {
        didSet {
            recomputeLocalReport()
            scheduleDebouncedAIAnalysis()
        }
    }

    public var characterCountMode: CharacterCountMode {
        didSet {
            recomputeLocalReport()
        }
    }

    public var showWordCountWidget: Bool
    public var showCharacterCountWidget: Bool
    public var isLiveCapturePaused: Bool
    public var activeCaptureChannel: CaptureChannel
    public var captureStatusMessage: String?
    public var reportSearchQuery: String = ""

    public private(set) var isAnalyzingWithAI: Bool = false
    public private(set) var aiStatusMessage: String?
    public private(set) var report: AnalysisReport

    private let engine: LocalLinguisticEngine
    private let geminiClient: GeminiFreeClient
    private let debounceNanoseconds: UInt64
    private var geminiSettings: GeminiSettingsController?
    private var lastLocalReport: AnalysisReport
    private var lastAIResult: GeminiAnalysisResult?
    private var aiTask: Task<Void, Never>?

    public init(
        initialText: String = "",
        characterCountMode: CharacterCountMode = .includingWhitespace,
        showWordCountWidget: Bool = true,
        showCharacterCountWidget: Bool = true,
        isLiveCapturePaused: Bool = false,
        engine: LocalLinguisticEngine = LocalLinguisticEngine(),
        geminiClient: GeminiFreeClient = GeminiFreeClient(),
        geminiSettings: GeminiSettingsController? = nil,
        debounceMilliseconds: UInt64 = 700
    ) {
        self.engine = engine
        self.geminiClient = geminiClient
        self.geminiSettings = geminiSettings
        self.debounceNanoseconds = debounceMilliseconds * 1_000_000
        self.sourceText = initialText
        self.characterCountMode = characterCountMode
        self.showWordCountWidget = showWordCountWidget
        self.showCharacterCountWidget = showCharacterCountWidget
        self.isLiveCapturePaused = isLiveCapturePaused
        self.activeCaptureChannel = .manual
        self.captureStatusMessage = nil

        let initialReport = engine.analyze(initialText, characterCountMode: characterCountMode)
        self.lastLocalReport = initialReport
        self.report = initialReport
    }

    /// Connects the ViewModel to `GeminiSettingsController` for BYOK debounced analysis.
    public func attachGeminiSettings(_ settings: GeminiSettingsController) {
        self.geminiSettings = settings
        scheduleDebouncedAIAnalysis()
    }

    /// Compact label rendered in Menu Bar Widget 1 (Word Count).
    public var wordWidgetLabel: String {
        "\(report.wordCount) W"
    }

    /// Compact label rendered in Menu Bar Widget 2 (Character Count).
    public var characterWidgetLabel: String {
        "\(report.displayedCharacterCount) C"
    }

    /// VoiceOver accessibility label for Menu Bar Widget 1.
    public var wordWidgetAccessibilityLabel: String {
        let noun = report.wordCount == 1 ? "word" : "words"
        return "LemmaGauge Word Count: \(report.wordCount) \(noun)"
    }

    /// VoiceOver accessibility label for Menu Bar Widget 2.
    public var characterWidgetAccessibilityLabel: String {
        let noun = report.displayedCharacterCount == 1 ? "character" : "characters"
        return "LemmaGauge Character Count: \(report.displayedCharacterCount) \(noun)"
    }

    public func updateHighlightedText(_ newText: String) {
        guard newText != sourceText else { return }
        sourceText = newText
    }

    /// Applies text received from Accessibility live highlight, opt-in clipboard, or macOS Services.
    /// Respects pause state and never overwrites text when a sensitive/protected field blocks capture.
    public func applyCapturedText(
        _ newText: String?,
        channel: CaptureChannel,
        blockedReason: String? = nil
    ) {
        guard !isLiveCapturePaused else { return }

        if let blockedReason {
            captureStatusMessage = blockedReason
            return
        }

        captureStatusMessage = nil
        guard let newText else { return }
        activeCaptureChannel = channel
        if newText != sourceText {
            sourceText = newText
        }
    }

    /// Sections filtered by `reportSearchQuery` (while keeping Fixed Rows 1-2 untouched).
    public var filteredSections: [ReportSection] {
        ReportSearchFilter(query: reportSearchQuery).apply(to: report.sections)
    }

    /// Inserts a search operator from `Help -> Insert Search Operator` into the active report search query.
    public func insertSearchOperator(_ op: ReportSearchOperator) {
        let trimmed = reportSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            reportSearchQuery = op.insertionSnippet
        } else if !trimmed.localizedCaseInsensitiveContains(op.insertionSnippet) {
            reportSearchQuery = "\(trimmed) \(op.insertionSnippet)"
        }
    }

    public func clearSearchQuery() {
        reportSearchQuery = ""
    }

    public func clearText() {
        aiTask?.cancel()
        aiTask = nil
        isAnalyzingWithAI = false
        aiStatusMessage = nil
        lastAIResult = nil
        sourceText = ""
        activeCaptureChannel = .manual
        captureStatusMessage = nil
    }

    /// Manually triggers an immediate AI analysis refresh for the current text (if BYOK + consent active).
    public func refreshAIAnalysisNow() {
        scheduleDebouncedAIAnalysis(immediate: true)
    }

    private func recomputeLocalReport() {
        let local = engine.analyze(sourceText, characterCountMode: characterCountMode)
        lastLocalReport = local
        if let lastAIResult, !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            report = ReportMerger.merge(local: local, aiResult: lastAIResult)
        } else {
            report = local
        }
    }

    private func scheduleDebouncedAIAnalysis(immediate: Bool = false) {
        aiTask?.cancel()
        aiTask = nil
        lastAIResult = nil
        aiStatusMessage = nil

        let textSnapshot = sourceText
        let trimmed = textSnapshot.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            isAnalyzingWithAI = false
            return
        }

        guard
            let geminiSettings,
            geminiSettings.isAIAnalysisEnabled,
            let apiKey = geminiSettings.loadAuthorizedAPIKey()
        else {
            isAnalyzingWithAI = false
            return
        }

        let modelID = geminiSettings.resolvedModelID
        let delay = immediate ? 0 : debounceNanoseconds

        aiTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if delay > 0 {
                try? await Task.sleep(nanoseconds: delay)
            }
            guard !Task.isCancelled, self.sourceText == textSnapshot else { return }

            self.isAnalyzingWithAI = true
            do {
                let aiResult = try await self.geminiClient.analyze(
                    text: textSnapshot,
                    apiKey: apiKey,
                    modelID: modelID
                )
                guard !Task.isCancelled, self.sourceText == textSnapshot else { return }
                self.lastAIResult = aiResult
                self.aiStatusMessage = nil
                self.report = ReportMerger.merge(local: self.lastLocalReport, aiResult: aiResult)
            } catch let clientError as GeminiClientError {
                guard !Task.isCancelled, self.sourceText == textSnapshot else { return }
                self.aiStatusMessage = clientError.localizedDescription
                self.report = self.lastLocalReport
            } catch {
                guard !Task.isCancelled, self.sourceText == textSnapshot else { return }
                self.aiStatusMessage = "Offline or network unavailable. Showing on-device metrics."
                self.report = self.lastLocalReport
            }
            self.isAnalyzingWithAI = false
        }
    }
}
