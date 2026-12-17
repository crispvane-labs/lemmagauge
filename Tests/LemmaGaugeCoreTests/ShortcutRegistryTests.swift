import Testing
@testable import LemmaGaugeCore

@Suite("Customizable Shortcut Keys Registry, Default Unassigned State & Alphabetical Guide Tests")
struct ShortcutRegistryTests {
    @Test("Vanilla / first-startup default has ZERO shortcut keys assigned to any element")
    func defaultBindingsAreCompletelyUnassigned() {
        let map = ShortcutBindingMap.defaultEmpty
        #expect(!map.hasAnyAssignedShortcuts)
        for action in AppShortcutAction.allCases {
            #expect(map.binding(for: action) == nil)
        }
        let rows = map.alphabeticalGuideRows()
        #expect(rows.count == AppShortcutAction.allCases.count)
        #expect(rows.allSatisfy { !$0.isAssigned && $0.bindingDisplay == "Not assigned" })
    }

    @Test("All app shortcut actions and Help guide rows sort strictly alphabetically")
    func alphabeticalOrderingOfAllShortcutActions() {
        let rows = ShortcutBindingMap.defaultEmpty.alphabeticalGuideRows()
        let titles = rows.map(\.title)
        let sortedTitles = titles.sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
        #expect(titles == sortedTitles)
        #expect(titles.first == "About LemmaGauge")
        #expect(titles.last == "Toggle Word Count Widget")
    }

    @Test("ShortcutBinding requires Command/Option/Control modifier unless using F1-F12")
    func shortcutBindingValidation() {
        // Bare letter or Shift-only letter must be rejected so typing in text fields never breaks
        #expect(ShortcutBinding(key: "a", modifiers: ShortcutModifiers()) == nil)
        #expect(ShortcutBinding(key: "a", modifiers: ShortcutModifiers(shift: true)) == nil)
        #expect(ShortcutBinding(key: "", modifiers: ShortcutModifiers(command: true)) == nil)

        // Valid modifier + key combinations succeed and format in canonical macOS glyph order
        let cmdShiftC = ShortcutBinding(key: "C", modifiers: ShortcutModifiers(command: true, shift: true))
        #expect(cmdShiftC != nil)
        #expect(cmdShiftC?.key == "c")
        #expect(cmdShiftC?.displayString == "⇧⌘C")
        #expect(cmdShiftC?.accessibilityDescription == "Shift Command C")

        let allMods = ShortcutBinding(
            key: ",",
            modifiers: ShortcutModifiers(command: true, shift: true, option: true, control: true)
        )
        #expect(allMods?.displayString == "⌃⌥⇧⌘,")

        // Function keys are valid even without modifiers
        let f5 = ShortcutBinding(key: "F5", modifiers: ShortcutModifiers())
        #expect(f5?.key == "f5")
        #expect(f5?.displayString == "F5")
    }

    @Test("Assigning a duplicate shortcut cleanly reassigns it without collisions")
    func conflictFreeAssignmentAndClearing() throws {
        var map = ShortcutBindingMap.defaultEmpty
        let shortcut = try #require(ShortcutBinding(key: "k", modifiers: ShortcutModifiers(command: true)))

        let displaced1 = map.assign(shortcut, to: .openSettings)
        #expect(displaced1 == nil)
        #expect(map.binding(for: .openSettings) == shortcut)

        // Assigning the exact same shortcut to another action clears it from the prior action
        let displaced2 = map.assign(shortcut, to: .searchHelp)
        #expect(displaced2 == .openSettings)
        #expect(map.binding(for: .openSettings) == nil)
        #expect(map.binding(for: .searchHelp) == shortcut)

        map.clear(action: .searchHelp)
        #expect(map.binding(for: .searchHelp) == nil)
        #expect(!map.hasAnyAssignedShortcuts)
    }

    @Test("JSON persistence round-trips cleanly and corrupt/missing JSON fails safely to unassigned")
    func jsonPersistenceAndCorruptFallback() throws {
        var map = ShortcutBindingMap.defaultEmpty
        let s1 = try #require(ShortcutBinding(key: ",", modifiers: ShortcutModifiers(command: true)))
        let s2 = try #require(ShortcutBinding(key: "c", modifiers: ShortcutModifiers(command: true, shift: true)))
        map.assign(s1, to: .openSettings)
        map.assign(s2, to: .copyNumberedReport)

        let json = map.encodedJSON()
        let restored = ShortcutBindingMap.decoded(from: json)
        #expect(restored == map)

        // Nil, empty, or malformed JSON restores strictly to unassigned default
        #expect(ShortcutBindingMap.decoded(from: nil) == .defaultEmpty)
        #expect(ShortcutBindingMap.decoded(from: "") == .defaultEmpty)
        #expect(ShortcutBindingMap.decoded(from: "{not-valid-json") == .defaultEmpty)
    }

    @MainActor
    @Test("ShortcutPreferencesStore persists updates, updates alphabetical guide live, and resets cleanly")
    func preferencesStoreLifecycle() throws {
        var persistedJSON: String?
        let store = ShortcutPreferencesStore { json in
            persistedJSON = json
        }
        #expect(!store.hasAnyAssignedShortcuts)

        let shortcut = try #require(ShortcutBinding(key: "0", modifiers: ShortcutModifiers(command: true)))
        store.assign(shortcut, to: .showLemmaGaugeReport)
        #expect(store.binding(for: .showLemmaGaugeReport) == shortcut)
        #expect(persistedJSON != nil)

        let guideRow = store.alphabeticalGuideRows().first { $0.action == .showLemmaGaugeReport }
        #expect(guideRow?.bindingDisplay == "⌘0")

        store.resetAllToUnassigned()
        #expect(!store.hasAnyAssignedShortcuts)
        #expect(persistedJSON == "{}")
    }
}
