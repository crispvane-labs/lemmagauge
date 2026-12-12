import Foundation
import Testing
@testable import LemmaGaugeCore

@Suite("LemmaGaugeCore LocalLinguisticEngine & Report Tests")
struct LocalLinguisticEngineTests {
    let engine = LocalLinguisticEngine()

    @Test("Empty string returns zero words, zero characters, and no irrelevant sections")
    func emptyString() {
        let report = engine.analyze("")
        #expect(report.wordCount == 0)
        #expect(report.characterCountIncludingSpaces == 0)
        #expect(report.characterCountExcludingSpaces == 0)
        #expect(report.displayedCharacterCount == 0)
        #expect(report.sections.isEmpty)
    }

    @Test("Whitespace-only input returns zero words, preserves raw character count, and omits dynamic sections")
    func whitespaceOnly() {
        let report = engine.analyze("   \t\n  ")
        #expect(report.wordCount == 0)
        #expect(report.characterCountIncludingSpaces == 7)
        #expect(report.characterCountExcludingSpaces == 0)
        #expect(report.sections.isEmpty)
    }

    @Test("Excluding-whitespace character count mode switches displayedCharacterCount accurately")
    func characterCountMode() {
        let report = engine.analyze("Hello world", characterCountMode: .excludingWhitespace)
        #expect(report.wordCount == 2)
        #expect(report.characterCountIncludingSpaces == 11)
        #expect(report.characterCountExcludingSpaces == 10)
        #expect(report.displayedCharacterCount == 10)
    }

    @Test("Sentence analysis counts words, characters, parts of speech, and omits absent punctuation")
    func fullSentenceAnalysis() {
        let sentence = "The lead engineer approved the blueprint yesterday."
        let report = engine.analyze(sentence)

        #expect(report.wordCount == 7)
        #expect(report.characterCountIncludingSpaces == sentence.count)

        // Sections must be sorted alphabetically:
        // "Mechanics of Writing vs. Speech" comes before "The Nine Parts of Speech"
        #expect(report.sections.map(\.category) == [
            .mechanicsOfWritingVsSpeech,
            .theNinePartsOfSpeech,
        ])

        // Check Mechanics section
        let mechanics = report.sections[0]
        #expect(mechanics.source == .localOffline)
        let punctuationItem = mechanics.items.first { $0.label == "Punctuation" }
        #expect(punctuationItem?.value == "1")
        #expect(punctuationItem?.detail == "1 periods")
        // Commas/semicolons/etc. were not present so must NOT appear in detail
        #expect(punctuationItem?.detail?.contains("commas") == false)

        // Check Nine Parts of Speech section
        let posSection = report.sections[1]
        #expect(posSection.source == .localOffline)
        #expect(posSection.items.contains { $0.label == "Nouns" })
        #expect(posSection.items.contains { $0.label == "Verbs" })
        #expect(posSection.items.contains { $0.label == "Determiners / Articles" })
        // Interjections are absent and must be omitted
        #expect(!posSection.items.contains { $0.label == "Interjections" })
    }

    @Test("All 11 ReportCategory cases sort strictly alphabetically by displayTitle")
    func alphabeticalCategoryOrder() {
        let sortedTitles = ReportCategory.allCases.sorted().map(\.displayTitle)
        let expectedTitles = [
            "Diction, Register, and Tone",
            "Discourse Type",
            "Emphasis & Nuance",
            "Figures of Speech — Schemes (Patterns of Structure and Sound)",
            "Figures of Speech — Tropes (Shifts in Meaning)",
            "Functional Roles in a Sentence",
            "Macro-Organization",
            "Mechanics of Writing vs. Speech",
            "Persuasive Appeals Types",
            "Structural Hierarchy (Smallest to Largest)",
            "The Nine Parts of Speech",
        ]
        #expect(sortedTitles == expectedTitles)
    }

    @Test("AnalysisReport omits empty sections and auto-omits speech cues on plain prose")
    func relevanceAndSpeechCueFiltering() {
        let speechOnlySection = ReportSection(
            category: .emphasisAndNuance,
            source: .geminiAI,
            items: [
                ReportItem(label: "Volume", value: "Moderate", isSpeechCue: true),
                ReportItem(label: "Facial Expressions", value: "N/A", isSpeechCue: true),
            ]
        )
        let mixedSection = ReportSection(
            category: .mechanicsOfWritingVsSpeech,
            source: .hybrid,
            items: [
                ReportItem(label: "Graphemes", value: "24", isSpeechCue: false),
                ReportItem(label: "Vocal Pauses", value: "2", isSpeechCue: true),
            ]
        )
        let emptySection = ReportSection(
            category: .persuasiveAppeals,
            source: .geminiAI,
            items: []
        )

        // Plain prose (includeSpeechCues = false)
        let proseReport = AnalysisReport(
            wordCount: 5,
            characterCountIncludingSpaces: 24,
            characterCountExcludingSpaces: 20,
            sections: [emptySection, mixedSection, speechOnlySection],
            includeSpeechCues: false
        )
        #expect(proseReport.sections.count == 1)
        #expect(proseReport.sections[0].category == .mechanicsOfWritingVsSpeech)
        #expect(proseReport.sections[0].items.map(\.label) == ["Graphemes"])

        // Transcript / dialogue mode (includeSpeechCues = true)
        let speechReport = AnalysisReport(
            wordCount: 5,
            characterCountIncludingSpaces: 24,
            characterCountExcludingSpaces: 20,
            sections: [emptySection, mixedSection, speechOnlySection],
            includeSpeechCues: true
        )
        #expect(speechReport.sections.map(\.category) == [
            .emphasisAndNuance,
            .mechanicsOfWritingVsSpeech,
        ])
        #expect(speechReport.sections[0].items.count == 2)
        #expect(speechReport.sections[1].items.count == 2)
    }

    @Test("Unicode emoji grapheme clusters, smart quotes, contractions, and dashes count cleanly")
    func unicodeAndPunctuationEdgeCases() {
        let text = "“Don’t panic”—she said! 🚀"
        let report = engine.analyze(text)

        // Emoji 🚀 is 1 extended grapheme cluster
        #expect(report.characterCountIncludingSpaces == text.count)
        #expect(report.wordCount >= 4)

        let mechanics = report.sections.first { $0.category == .mechanicsOfWritingVsSpeech }
        #expect(mechanics != nil)
        let punctuation = mechanics?.items.first { $0.label == "Punctuation" }
        #expect(punctuation?.detail?.contains("quotation marks") == true)
        #expect(punctuation?.detail?.contains("apostrophes") == true)
        #expect(punctuation?.detail?.contains("dashes") == true)
        #expect(punctuation?.detail?.contains("exclamation marks") == true)
    }

    @Test("Numbered report formatter places Word Count on row 1, Character Count on row 2, and numbered lists below")
    func formattedNumberedReportOutput() {
        let report = engine.analyze("Quick brown fox.")
        let output = report.formattedNumberedReport()
        let lines = output.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)

        #expect(lines[0] == "Word Count: 3")
        #expect(lines[1] == "Character Count: 16")
        #expect(output.contains("Mechanics of Writing vs. Speech [On-Device]"))
        #expect(output.contains("The Nine Parts of Speech [On-Device]"))
        #expect(output.contains("1. "))
    }
}
