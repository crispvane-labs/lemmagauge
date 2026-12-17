import Testing
@testable import LemmaGaugeCore

@Suite("Help Menu Alphabetical Order, Search Catalog & Report Operator Tests")
struct HelpCatalogAndSearchTests {
    @Test("All Help dropdown items below Search Help sort strictly alphabetically and exclude About")
    func helpMenuItemsAlphabeticalOrder() {
        let dropdownTitles = HelpMenuItem.helpMenuDropdownCases.map(\.title)
        let expected = [
            "Features and Usage guide",
            "Insert Search Operator",
            "Legal & Licenses",
            "Privacy & Security",
            "Report a Concern",
            "Search Operator & Command Reference",
            "Shortcut Keys",
            "Third Party Notices & Consent",
        ]
        #expect(dropdownTitles == expected)
        // About and Shortcut Keys remain preserved and searchable in HelpCatalog
        #expect(HelpCatalog.topic(id: "about-lemmagauge") != nil)
        #expect(HelpCatalog.topic(id: "shortcut-keys-guide") != nil)
    }

    @Test("HelpCatalog search matches topics by title, keyword, and body and returns all on empty query")
    func helpCatalogSearch() {
        #expect(HelpCatalog.search("").count == HelpCatalog.allTopics.count)
        #expect(HelpCatalog.search("   ").count == HelpCatalog.allTopics.count)

        let geminiMatches = HelpCatalog.search("keychain")
        #expect(geminiMatches.contains { $0.id == "features-gemini-setup" })
        #expect(geminiMatches.contains { $0.id == "privacy-zero-pii" })

        let operatorMatches = HelpCatalog.search("source:local")
        #expect(operatorMatches.contains { $0.id == "search-operator-reference" })

        #expect(HelpCatalog.search("zzzz-no-match-999").isEmpty)
    }

    @Test("ReportSearchFilter applies category, source, speech, and word operators accurately")
    func reportSearchOperators() {
        let sections: [ReportSection] = [
            ReportSection(
                category: .figuresOfSpeechTropes,
                source: .geminiAI,
                items: [
                    ReportItem(label: "Metaphor", value: "time is a thief", isSpeechCue: false),
                ]
            ),
            ReportSection(
                category: .mechanicsOfWritingVsSpeech,
                source: .hybrid,
                items: [
                    ReportItem(label: "Graphemes", value: "16", isSpeechCue: false),
                    ReportItem(label: "Vocal Pauses", value: "1", isSpeechCue: true),
                ]
            ),
            ReportSection(
                category: .theNinePartsOfSpeech,
                source: .localOffline,
                items: [
                    ReportItem(label: "Nouns", value: "2", detail: "time, thief", isSpeechCue: false),
                ]
            ),
        ]

        // category: filter
        let tropesOnly = ReportSearchFilter(query: "category:tropes").apply(to: sections)
        #expect(tropesOnly.map(\.category) == [.figuresOfSpeechTropes])

        // source:local includes localOffline and hybrid
        let localOnly = ReportSearchFilter(query: "source:local").apply(to: sections)
        #expect(localOnly.map(\.category) == [.mechanicsOfWritingVsSpeech, .theNinePartsOfSpeech])

        // source:ai includes geminiAI and hybrid
        let aiOnly = ReportSearchFilter(query: "source:ai").apply(to: sections)
        #expect(aiOnly.map(\.category) == [.figuresOfSpeechTropes, .mechanicsOfWritingVsSpeech])

        // speech:only keeps only speech cues
        let speechOnly = ReportSearchFilter(query: "speech:only").apply(to: sections)
        #expect(speechOnly.count == 1)
        #expect(speechOnly[0].items.map(\.label) == ["Vocal Pauses"])

        // word: filter matches across label/value/detail
        let thiefOnly = ReportSearchFilter(query: "word:thief").apply(to: sections)
        #expect(thiefOnly.map(\.category) == [.figuresOfSpeechTropes, .theNinePartsOfSpeech])
    }

    @Test("ViewModel inserts search operators without duplicating and keeps fixed Word/Character counts intact")
    @MainActor
    func viewModelInsertSearchOperator() {
        let vm = LemmaGaugeViewModel(initialText: "The quick brown fox.")
        #expect(vm.report.wordCount == 4)
        #expect(vm.filteredSections.count == 2)

        vm.insertSearchOperator(.category)
        #expect(vm.reportSearchQuery == "category:")

        vm.reportSearchQuery = "category:speech"
        #expect(vm.filteredSections.map(\.category) == [.mechanicsOfWritingVsSpeech, .theNinePartsOfSpeech])

        vm.reportSearchQuery = "category:nonexistent"
        #expect(vm.filteredSections.isEmpty)
        // Fixed top rows stay completely unaffected
        #expect(vm.report.wordCount == 4)
        #expect(vm.report.displayedCharacterCount == 20)

        vm.clearSearchQuery()
        #expect(vm.filteredSections.count == 2)
    }

    @Test("Top-level menu bar items on the same row as Help sort strictly alphabetically after App Name menu")
    func topLevelMenuBarAlphabeticalOrder() {
        let input = ["LemmaGauge", "File", "Edit", "View", "Settings", "Window", "Help"]
        #expect(!MenuBarTopLevelSorter.isAlreadySorted(input))
        let sorted = MenuBarTopLevelSorter.sortedTopLevelMenuTitles(input)
        #expect(sorted == ["LemmaGauge", "Edit", "File", "Help", "Settings", "View", "Window"])
        #expect(MenuBarTopLevelSorter.isAlreadySorted(sorted))
        // Repeated sort is idempotent
        #expect(MenuBarTopLevelSorter.sortedTopLevelMenuTitles(sorted) == sorted)
        // Out-of-order single-window menu bar (without File menu) is detected immediately
        let swiftUIDefault = ["LemmaGauge", "Edit", "View", "Settings", "Window", "Help"]
        #expect(!MenuBarTopLevelSorter.isAlreadySorted(swiftUIDefault))
        #expect(
            MenuBarTopLevelSorter.sortedTopLevelMenuTitles(swiftUIDefault)
                == ["LemmaGauge", "Edit", "Help", "Settings", "View", "Window"]
        )
    }

    @Test("ZeroPIIDiagnosticBuilder outputs safe metadata without user text or secrets")
    func zeroPIIDiagnostics() {
        let summary = ZeroPIIDiagnosticBuilder.build(
            appVersion: "0.1.0",
            channel: "Direct Notarized (Hardened Runtime)",
            aiReadiness: "Offline Only",
            isLiveCapturePaused: false,
            osVersion: "macOS 26.0"
        )
        #expect(summary.contains("App Version: 0.1.0"))
        #expect(summary.contains("User Text Included: None"))
        #expect(!summary.contains("/Users/"))
    }
}
