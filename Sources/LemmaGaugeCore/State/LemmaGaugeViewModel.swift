import Foundation
import Observation

/// Main-actor observable state driving LemmaGauge's two menu bar widgets and single main window.
@MainActor
@Observable
public final class LemmaGaugeViewModel {
    public private(set) var sourceText: String {
        didSet {
            // AI sections describe the previous text: drop them before recomputing so they are never
            // displayed (or copied) as an analysis of the new text while the next request is pending.
            lastAIResult = nil
            isAIAnalysisTruncated = false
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

    /// `true` when the captured text is longer than the on-device engine analyses (counts cover a prefix only).
    public private(set) var isLocalAnalysisTruncated: Bool = false
    /// `true` when the merged AI sections were produced from a prefix of the captured text only.
    public private(set) var isAIAnalysisTruncated: Bool = false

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
        self.isLocalAnalysisTruncated = initialText.count > LocalLinguisticEngine.maxAnalyzedCharacters
        if geminiSettings != nil {
            observeAIAuthorization()
        }
    }

    /// Connects the ViewModel to `GeminiSettingsController` for BYOK debounced analysis.
    /// Safe to call repeatedly: re-attaching the same controller is a no-op.
    public func attachGeminiSettings(_ settings: GeminiSettingsController) {
        guard geminiSettings !== settings else { return }
        self.geminiSettings = settings
        authorizationObservationGeneration += 1
        observeAIAuthorization()
        scheduleDebouncedAIAnalysis()
    }

    /// Plain-language notice shown (and announced) whenever any displayed figure covers only part of the text.
    public var truncationNotice: String? {
        if isLocalAnalysisTruncated {
            return "Text is longer than \(LocalLinguisticEngine.maxAnalyzedCharacters.formatted()) characters. "
                + "Counts cover the first \(LocalLinguisticEngine.maxAnalyzedCharacters.formatted()) characters only."
        }
        if isAIAnalysisTruncated {
            return "AI-assisted sections cover the first "
                + "\(GeminiFreeClient.maxInputCharactersForAI.formatted()) characters only."
        }
        return nil
    }

    /// Re-evaluates AI authorization immediately. Called automatically whenever consent, the stored key,
    /// or the selected model changes; also safe to call directly.
    ///
    /// - Authorization lost (consent revoked / key deleted): cancels any pending or in-flight upload, removes
    ///   AI-derived sections from the report, and clears the in-memory AI cache.
    /// - Authorization present: re-runs analysis for the current text with the current model.
    public func aiAuthorizationDidChange() {
        let isAuthorized = geminiSettings?.isAIAnalysisEnabled ?? false
        if isAuthorized {
            scheduleDebouncedAIAnalysis(immediate: true)
        } else {
            aiTask?.cancel()
            aiTask = nil
            isAnalyzingWithAI = false
            aiStatusMessage = nil
            lastAIResult = nil
            isAIAnalysisTruncated = false
            report = lastLocalReport
            let client = geminiClient
            Task { await client.clearCache() }
        }
    }

    private var authorizationObservationGeneration = 0

    /// Observes the settings controller so a consent revocation, key deletion, or model change takes effect
    /// at once instead of waiting for the next text change.
    private func observeAIAuthorization() {
        guard let settings = geminiSettings else { return }
        let generation = authorizationObservationGeneration
        withObservationTracking {
            _ = settings.isAIAnalysisEnabled
            _ = settings.resolvedModelID
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.authorizationObservationGeneration == generation else { return }
                self.aiAuthorizationDidChange()
                self.observeAIAuthorization()
            }
        }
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
    /// Never overwrites text when a sensitive/protected field blocks capture.
    ///
    /// "Pause Sync" gates the passive channels (live highlight and clipboard watch). A capture the user
    /// explicitly asked for (`Services → Analyze with LemmaGauge`, manual input) is always honoured, so the
    /// Services command never appears to do nothing.
    public func applyCapturedText(
        _ newText: String?,
        channel: CaptureChannel,
        blockedReason: String? = nil
    ) {
        let isPassiveChannel = (channel == .liveHighlight || channel == .clipboard)
        guard !(isLiveCapturePaused && isPassiveChannel) else { return }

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
        isAIAnalysisTruncated = false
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
        isLocalAnalysisTruncated = local.characterCountIncludingSpaces >= LocalLinguisticEngine.maxAnalyzedCharacters
            && sourceText.count > LocalLinguisticEngine.maxAnalyzedCharacters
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
        isAIAnalysisTruncated = false

        let textSnapshot = sourceText
        let trimmed = textSnapshot.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            isAnalyzingWithAI = false
            return
        }

        guard let geminiSettings, geminiSettings.isAIAnalysisEnabled else {
            isAnalyzingWithAI = false
            return
        }

        let delay = immediate ? 0 : debounceNanoseconds

        aiTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if delay > 0 {
                try? await Task.sleep(nanoseconds: delay)
            }
            guard !Task.isCancelled, self.sourceText == textSnapshot else { return }

            // Authorization is re-checked AFTER the debounce, and the key and model are read only now.
            // Consent revoked (or the key deleted) during the wait must never result in an upload,
            // and the secret is not held in memory while the task merely sleeps.
            guard
                let settings = self.geminiSettings,
                settings.isAIAnalysisEnabled,
                let apiKey = settings.loadAuthorizedAPIKey(),
                !apiKey.isEmpty
            else {
                self.isAnalyzingWithAI = false
                return
            }
            let modelID = settings.resolvedModelID

            self.isAnalyzingWithAI = true
            do {
                let aiResult = try await self.geminiClient.analyze(
                    text: textSnapshot,
                    apiKey: apiKey,
                    modelID: modelID
                )
                // A result that arrives after authorization was withdrawn is discarded, not displayed.
                guard
                    !Task.isCancelled,
                    self.sourceText == textSnapshot,
                    self.geminiSettings?.isAIAnalysisEnabled == true
                else { return }
                self.lastAIResult = aiResult
                self.aiStatusMessage = nil
                self.isAIAnalysisTruncated = textSnapshot.count > GeminiFreeClient.maxInputCharactersForAI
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
