import Foundation
import Observation

/// Main-actor observable state driving LemmaGauge's two menu bar widgets and single main window.
@MainActor
@Observable
public final class LemmaGaugeViewModel {
    public var sourceText: String {
        didSet {
            recomputeLocalReport()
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

    public private(set) var report: AnalysisReport

    private let engine: LocalLinguisticEngine

    public init(
        initialText: String = "",
        characterCountMode: CharacterCountMode = .includingWhitespace,
        showWordCountWidget: Bool = true,
        showCharacterCountWidget: Bool = true,
        isLiveCapturePaused: Bool = false,
        engine: LocalLinguisticEngine = LocalLinguisticEngine()
    ) {
        self.engine = engine
        self.sourceText = initialText
        self.characterCountMode = characterCountMode
        self.showWordCountWidget = showWordCountWidget
        self.showCharacterCountWidget = showCharacterCountWidget
        self.isLiveCapturePaused = isLiveCapturePaused
        self.activeCaptureChannel = .manual
        self.captureStatusMessage = nil
        self.report = engine.analyze(initialText, characterCountMode: characterCountMode)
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

    public func clearText() {
        sourceText = ""
        activeCaptureChannel = .manual
        captureStatusMessage = nil
    }

    private func recomputeLocalReport() {
        report = engine.analyze(sourceText, characterCountMode: characterCountMode)
    }
}
