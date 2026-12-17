import Foundation
import Observation

/// Every customizable element/function across LemmaGauge that can be assigned a keyboard shortcut.
/// Sorted strictly alphabetically by `displayTitle`.
public enum AppShortcutAction: String, CaseIterable, Identifiable, Codable, Sendable, Equatable, Hashable, Comparable {
    case aboutLemmaGauge = "about_lemma_gauge"
    case clearSearchFilter = "clear_search_filter"
    case copyDiagnosticSummary = "copy_diagnostic_summary"
    case copyNumberedReport = "copy_numbered_report"
    case focusReportSearch = "focus_report_search"
    case openSettings = "open_settings"
    case pauseOrResumeLiveCapture = "pause_or_resume_live_capture"
    case quitLemmaGauge = "quit_lemma_gauge"
    case searchHelp = "search_help"
    case shortcutKeysGuide = "shortcut_keys_guide"
    case showLemmaGaugeReport = "show_lemma_gauge_report"
    case toggleCharacterCountWidget = "toggle_character_count_widget"
    case toggleWordCountWidget = "toggle_word_count_widget"

    public var id: String { rawValue }

    /// All actions sorted strictly alphabetically by `displayTitle`.
    public static var alphabeticalCases: [AppShortcutAction] {
        allCases.sorted()
    }

    public var displayTitle: String {
        switch self {
        case .aboutLemmaGauge:
            return "About LemmaGauge"
        case .clearSearchFilter:
            return "Clear Search Filter"
        case .copyDiagnosticSummary:
            return "Copy Diagnostic Summary (Zero-PII)"
        case .copyNumberedReport:
            return "Copy Numbered Report"
        case .focusReportSearch:
            return "Focus Report Search"
        case .openSettings:
            return "Open Settings"
        case .pauseOrResumeLiveCapture:
            return "Pause / Resume Live Capture"
        case .quitLemmaGauge:
            return "Quit LemmaGauge"
        case .searchHelp:
            return "Search Help"
        case .shortcutKeysGuide:
            return "Shortcut Keys Guide"
        case .showLemmaGaugeReport:
            return "Show LemmaGauge Report"
        case .toggleCharacterCountWidget:
            return "Toggle Character Count Widget"
        case .toggleWordCountWidget:
            return "Toggle Word Count Widget"
        }
    }

    /// The part of the app where this element/function lives.
    public var appArea: String {
        switch self {
        case .aboutLemmaGauge, .quitLemmaGauge:
            return "App Menu"
        case .clearSearchFilter, .copyNumberedReport, .focusReportSearch, .pauseOrResumeLiveCapture:
            return "Main Window"
        case .copyDiagnosticSummary, .searchHelp, .shortcutKeysGuide:
            return "Help Menu"
        case .openSettings:
            return "Settings Menu"
        case .showLemmaGaugeReport:
            return "Window Menu"
        case .toggleCharacterCountWidget, .toggleWordCountWidget:
            return "Menu Bar Widgets"
        }
    }

    public static func < (lhs: AppShortcutAction, rhs: AppShortcutAction) -> Bool {
        lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending
    }
}

/// Modifier flags for a customizable macOS keyboard shortcut.
public struct ShortcutModifiers: Codable, Equatable, Hashable, Sendable {
    public var command: Bool
    public var shift: Bool
    public var option: Bool
    public var control: Bool

    public init(
        command: Bool = false,
        shift: Bool = false,
        option: Bool = false,
        control: Bool = false
    ) {
        self.command = command
        self.shift = shift
        self.option = option
        self.control = control
    }

    public var isEmpty: Bool {
        !command && !shift && !option && !control
    }

    /// True if at least one non-shift command/control/option modifier is held.
    public var hasCommandControlOrOption: Bool {
        command || control || option
    }

    /// Canonical macOS symbol order: Control (⌃), Option (⌥), Shift (⇧), Command (⌘).
    public var symbolString: String {
        var result = ""
        if control { result += "⌃" }
        if option { result += "⌥" }
        if shift { result += "⇧" }
        if command { result += "⌘" }
        return result
    }

    public var spokenParts: [String] {
        var parts: [String] = []
        if control { parts.append("Control") }
        if option { parts.append("Option") }
        if shift { parts.append("Shift") }
        if command { parts.append("Command") }
        return parts
    }
}

/// A validated, persistable keyboard shortcut binding (normalized key + modifier flags).
public struct ShortcutBinding: Codable, Equatable, Hashable, Sendable {
    public let key: String
    public let modifiers: ShortcutModifiers

    /// Supported named non-printable keys.
    public static let namedKeys: Set<String> = [
        "return", "tab", "space", "delete", "escape",
        "up", "down", "left", "right",
        "f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8", "f9", "f10", "f11", "f12"
    ]

    public static let functionKeys: Set<String> = [
        "f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8", "f9", "f10", "f11", "f12"
    ]

    public init?(key rawKey: String, modifiers: ShortcutModifiers) {
        let normalized = Self.normalizeKey(rawKey)
        guard !normalized.isEmpty else { return nil }
        let isFunctionKey = Self.functionKeys.contains(normalized)
        // Require Command, Control, or Option unless using a dedicated Function key (F1-F12),
        // so bare letters/digits cannot hijack typing in text fields.
        guard isFunctionKey || modifiers.hasCommandControlOrOption else { return nil }
        self.key = normalized
        self.modifiers = modifiers
    }

    /// Normalizes a raw key string into a canonical lowercase token.
    public static func normalizeKey(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .newlines)
        let lower = trimmed.lowercased()
        if namedKeys.contains(lower) {
            return lower
        }
        if raw == " " {
            return "space"
        }
        if trimmed.count == 1, let scalar = trimmed.unicodeScalars.first, !scalar.properties.isWhitespace {
            return lower
        }
        return ""
    }

    /// Canonical macOS display badge (e.g., `⇧⌘C`, `⌘,`, `⌥⌘P`, `F5`).
    public var displayString: String {
        modifiers.symbolString + Self.displayKeySymbol(for: key)
    }

    /// VoiceOver-friendly description (e.g., `"Shift Command C"`).
    public var accessibilityDescription: String {
        let keyName = Self.spokenKeyName(for: key)
        let parts = modifiers.spokenParts + [keyName]
        return parts.joined(separator: " ")
    }

    private static func displayKeySymbol(for normalizedKey: String) -> String {
        switch normalizedKey {
        case "return": return "↩"
        case "tab": return "⇥"
        case "space": return "Space"
        case "delete": return "⌫"
        case "escape": return "⎋"
        case "up": return "↑"
        case "down": return "↓"
        case "left": return "←"
        case "right": return "→"
        default:
            return normalizedKey.uppercased()
        }
    }

    private static func spokenKeyName(for normalizedKey: String) -> String {
        switch normalizedKey {
        case "return": return "Return"
        case "tab": return "Tab"
        case "space": return "Space"
        case "delete": return "Delete"
        case "escape": return "Escape"
        case "up": return "Up Arrow"
        case "down": return "Down Arrow"
        case "left": return "Left Arrow"
        case "right": return "Right Arrow"
        case ",": return "Comma"
        case ".": return "Period"
        case "/": return "Slash"
        case "?": return "Question Mark"
        default:
            return normalizedKey.uppercased()
        }
    }
}

/// One row in the alphabetical Help -> Shortcut Keys guide.
public struct ShortcutGuideRow: Identifiable, Equatable, Sendable {
    public let action: AppShortcutAction
    public let binding: ShortcutBinding?

    public var id: String { action.id }
    public var title: String { action.displayTitle }
    public var appArea: String { action.appArea }
    public var bindingDisplay: String { binding?.displayString ?? "Not assigned" }
    public var isAssigned: Bool { binding != nil }

    public init(action: AppShortcutAction, binding: ShortcutBinding?) {
        self.action = action
        self.binding = binding
    }
}

/// Pure, testable value-type codec and conflict-safe state for customizable app shortcut bindings.
/// Vanilla / first-startup default is strictly empty (`[:]`) — zero shortcut keys assigned.
public struct ShortcutBindingMap: Equatable, Sendable {
    public static let defaultEmpty = ShortcutBindingMap(bindings: [:])

    public private(set) var bindings: [AppShortcutAction: ShortcutBinding]

    public init(bindings: [AppShortcutAction: ShortcutBinding] = [:]) {
        self.bindings = bindings
    }

    public func binding(for action: AppShortcutAction) -> ShortcutBinding? {
        bindings[action]
    }

    public var hasAnyAssignedShortcuts: Bool {
        !bindings.isEmpty
    }

    /// Assigns `binding` to `action`, automatically clearing any other action that previously
    /// held the same shortcut so no two elements collide. Returns the displaced action, if any.
    @discardableResult
    public mutating func assign(_ binding: ShortcutBinding, to action: AppShortcutAction) -> AppShortcutAction? {
        var displacedAction: AppShortcutAction?
        for (existingAction, existingBinding) in bindings where existingAction != action && existingBinding == binding {
            displacedAction = existingAction
            bindings.removeValue(forKey: existingAction)
        }
        bindings[action] = binding
        return displacedAction
    }

    public mutating func clear(action: AppShortcutAction) {
        bindings.removeValue(forKey: action)
    }

    public mutating func resetAllToUnassigned() {
        bindings.removeAll()
    }

    /// Returns all app elements sorted strictly alphabetically with their current binding (or unassigned).
    public func alphabeticalGuideRows() -> [ShortcutGuideRow] {
        AppShortcutAction.alphabeticalCases.map { action in
            ShortcutGuideRow(action: action, binding: bindings[action])
        }
    }

    /// Encodes bindings as JSON for UserDefaults persistence.
    public func encodedJSON() -> String {
        let rawMap = Dictionary(uniqueKeysWithValues: bindings.map { ($0.key.rawValue, $0.value) })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(rawMap),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    /// Decodes persisted JSON, failing safely to `defaultEmpty` (all unassigned) if missing or corrupt.
    public static func decoded(from json: String?) -> ShortcutBindingMap {
        guard let json, !json.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let data = json.data(using: .utf8),
              let rawMap = try? JSONDecoder().decode([String: ShortcutBinding].self, from: data) else {
            return .defaultEmpty
        }

        var result = ShortcutBindingMap.defaultEmpty
        // Deterministic alphabetical order when restoring so duplicate keys in tampered JSON resolve cleanly.
        for action in AppShortcutAction.alphabeticalCases {
            if let rawBinding = rawMap[action.rawValue],
               let validated = ShortcutBinding(key: rawBinding.key, modifiers: rawBinding.modifiers) {
                result.assign(validated, to: action)
            }
        }
        return result
    }
}

/// Observable runtime controller backing customizable shortcut keys across Settings, Help, and menu commands.
@MainActor
@Observable
public final class ShortcutPreferencesStore {
    public private(set) var map: ShortcutBindingMap
    public var statusMessage: String?

    private let onPersist: ((String) -> Void)?

    public init(
        initialMap: ShortcutBindingMap = .defaultEmpty,
        onPersist: ((String) -> Void)? = nil
    ) {
        self.map = initialMap
        self.onPersist = onPersist
    }

    public func binding(for action: AppShortcutAction) -> ShortcutBinding? {
        map.binding(for: action)
    }

    public var hasAnyAssignedShortcuts: Bool {
        map.hasAnyAssignedShortcuts
    }

    public func alphabeticalGuideRows() -> [ShortcutGuideRow] {
        map.alphabeticalGuideRows()
    }

    public func load(fromJSON json: String?) {
        let decoded = ShortcutBindingMap.decoded(from: json)
        if map != decoded {
            map = decoded
        }
    }

    @discardableResult
    public func assign(_ binding: ShortcutBinding, to action: AppShortcutAction) -> AppShortcutAction? {
        let displaced = map.assign(binding, to: action)
        if let displaced {
            statusMessage = "Assigned \(binding.displayString) to \(action.displayTitle) (cleared from \(displaced.displayTitle))."
        } else {
            statusMessage = "Assigned \(binding.displayString) to \(action.displayTitle)."
        }
        persist()
        return displaced
    }

    public func clear(action: AppShortcutAction) {
        guard map.binding(for: action) != nil else { return }
        map.clear(action: action)
        statusMessage = "Cleared shortcut for \(action.displayTitle)."
        persist()
    }

    public func resetAllToUnassigned() {
        guard map.hasAnyAssignedShortcuts else { return }
        map.resetAllToUnassigned()
        statusMessage = "Reset all shortcut keys to unassigned."
        persist()
    }

    private func persist() {
        onPersist?(map.encodedJSON())
    }
}
