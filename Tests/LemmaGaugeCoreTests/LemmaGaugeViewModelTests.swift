import Testing
@testable import LemmaGaugeCore

@Suite("LemmaGaugeViewModel Menu Bar & Report State Tests")
@MainActor
struct LemmaGaugeViewModelTests {
    @Test("Initial empty state formats menu bar widgets as 0 W and 0 C with empty dynamic sections")
    func initialEmptyState() {
        let vm = LemmaGaugeViewModel()
        #expect(vm.wordWidgetLabel == "0 W")
        #expect(vm.characterWidgetLabel == "0 C")
        #expect(vm.wordWidgetAccessibilityLabel == "LemmaGauge Word Count: 0 words")
        #expect(vm.characterWidgetAccessibilityLabel == "LemmaGauge Character Count: 0 characters")
        #expect(vm.report.sections.isEmpty)
    }

    @Test("Updating text recalculates both menu bar widgets and alphabetically sorted report sections live")
    func liveTextUpdate() {
        let vm = LemmaGaugeViewModel()
        vm.updateHighlightedText("The lead engineer approved the blueprint.")

        #expect(vm.wordWidgetLabel == "6 W")
        #expect(vm.characterWidgetLabel == "41 C")
        #expect(vm.report.sections.map(\.category) == [
            .mechanicsOfWritingVsSpeech,
            .theNinePartsOfSpeech,
        ])
    }

    @Test("Switching characterCountMode immediately updates the Character Count menu bar widget and fixed row 2")
    func characterCountModeToggle() {
        let vm = LemmaGaugeViewModel(initialText: "Hello world")
        #expect(vm.characterWidgetLabel == "11 C")

        vm.characterCountMode = .excludingWhitespace
        #expect(vm.characterWidgetLabel == "10 C")
        #expect(vm.report.displayedCharacterCount == 10)
    }

    @Test("Singular word/character counts use singular VoiceOver labels")
    func singularAccessibilityLabels() {
        let vm = LemmaGaugeViewModel(initialText: "A")
        #expect(vm.wordWidgetAccessibilityLabel == "LemmaGauge Word Count: 1 word")
        #expect(vm.characterWidgetAccessibilityLabel == "LemmaGauge Character Count: 1 character")
    }

    @Test("Clearing text resets both widgets to 0 and hides all dynamic categories")
    func clearTextResetsState() {
        let vm = LemmaGaugeViewModel(initialText: "Quick brown fox.")
        #expect(vm.report.wordCount == 3)
        #expect(!vm.report.sections.isEmpty)

        vm.clearText()
        #expect(vm.wordWidgetLabel == "0 W")
        #expect(vm.characterWidgetLabel == "0 C")
        #expect(vm.report.sections.isEmpty)
    }
}
