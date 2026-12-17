#if os(macOS)
import AppKit
import LemmaGaugeCore
import SwiftUI

extension ShortcutBinding {
    /// Converts this persisted `ShortcutBinding` into a native SwiftUI `KeyboardShortcut`.
    var swiftUIKeyboardShortcut: KeyboardShortcut? {
        guard let equivalent = swiftUIKeyEquivalent else { return nil }
        var eventModifiers: EventModifiers = []
        if modifiers.command { eventModifiers.insert(.command) }
        if modifiers.shift { eventModifiers.insert(.shift) }
        if modifiers.option { eventModifiers.insert(.option) }
        if modifiers.control { eventModifiers.insert(.control) }
        return KeyboardShortcut(equivalent, modifiers: eventModifiers)
    }

    private var swiftUIKeyEquivalent: KeyEquivalent? {
        switch key {
        case "return": return .return
        case "tab": return .tab
        case "space": return .space
        case "delete": return .delete
        case "escape": return .escape
        case "up": return .upArrow
        case "down": return .downArrow
        case "left": return .leftArrow
        case "right": return .rightArrow
        case "f1": return KeyEquivalent(Character(UnicodeScalar(NSF1FunctionKey)!))
        case "f2": return KeyEquivalent(Character(UnicodeScalar(NSF2FunctionKey)!))
        case "f3": return KeyEquivalent(Character(UnicodeScalar(NSF3FunctionKey)!))
        case "f4": return KeyEquivalent(Character(UnicodeScalar(NSF4FunctionKey)!))
        case "f5": return KeyEquivalent(Character(UnicodeScalar(NSF5FunctionKey)!))
        case "f6": return KeyEquivalent(Character(UnicodeScalar(NSF6FunctionKey)!))
        case "f7": return KeyEquivalent(Character(UnicodeScalar(NSF7FunctionKey)!))
        case "f8": return KeyEquivalent(Character(UnicodeScalar(NSF8FunctionKey)!))
        case "f9": return KeyEquivalent(Character(UnicodeScalar(NSF9FunctionKey)!))
        case "f10": return KeyEquivalent(Character(UnicodeScalar(NSF10FunctionKey)!))
        case "f11": return KeyEquivalent(Character(UnicodeScalar(NSF11FunctionKey)!))
        case "f12": return KeyEquivalent(Character(UnicodeScalar(NSF12FunctionKey)!))
        default:
            guard key.count == 1, let firstChar = key.first else { return nil }
            return KeyEquivalent(firstChar)
        }
    }

    /// Parses a live macOS key-down `NSEvent` into a validated `ShortcutBinding`.
    static func from(keyDownEvent event: NSEvent) -> ShortcutBinding? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let modifiers = ShortcutModifiers(
            command: flags.contains(.command),
            shift: flags.contains(.shift),
            option: flags.contains(.option),
            control: flags.contains(.control)
        )

        if let specialKey = namedKey(forKeyCode: event.keyCode) {
            return ShortcutBinding(key: specialKey, modifiers: modifiers)
        }

        // Prefer charactersIgnoringModifiers so Option/Shift combinations map to the physical key
        // (e.g., Shift+Command+C -> "c" with shift+command, Command+, -> "," with command).
        guard let rawChars = event.charactersIgnoringModifiers, !rawChars.isEmpty else {
            return nil
        }
        return ShortcutBinding(key: rawChars, modifiers: modifiers)
    }

    private static func namedKey(forKeyCode keyCode: UInt16) -> String? {
        switch keyCode {
        case 36, 76: return "return"
        case 48: return "tab"
        case 49: return "space"
        case 51, 117: return "delete"
        case 53: return "escape"
        case 126: return "up"
        case 125: return "down"
        case 123: return "left"
        case 124: return "right"
        case 122: return "f1"
        case 120: return "f2"
        case 99: return "f3"
        case 118: return "f4"
        case 96: return "f5"
        case 97: return "f6"
        case 98: return "f7"
        case 100: return "f8"
        case 101: return "f9"
        case 109: return "f10"
        case 103: return "f11"
        case 111: return "f12"
        default:
            return nil
        }
    }
}

extension View {
    /// Applies a keyboard shortcut ONLY when the user has explicitly assigned one.
    /// Vanilla / first-startup state passes `nil`, leaving the control unassigned.
    @ViewBuilder
    func optionalKeyboardShortcut(_ binding: ShortcutBinding?) -> some View {
        if let shortcut = binding?.swiftUIKeyboardShortcut {
            self.keyboardShortcut(shortcut)
        } else {
            self
        }
    }
}

/// Interactive alphabetical Shortcut Keys editor rendered inside Settings.
struct ShortcutKeysSettingsEditor: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var shortcutStore: ShortcutPreferencesStore

    @State private var recordingAction: AppShortcutAction?
    @State private var validationWarning: String?
    @State private var keyMonitor: Any?

    private var palette: MonochromePalette {
        MonochromePalette(colorScheme: colorScheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("All shortcut keys are unassigned by default on a fresh install. Select Record on any element to assign a custom shortcut (requires ⌘, ⌥, ⌃, or F1–F12). Press Esc to cancel recording.")
                .font(.caption)
                .foregroundStyle(palette.secondaryInk)

            VStack(spacing: 6) {
                ForEach(shortcutStore.alphabeticalGuideRows()) { row in
                    shortcutRow(row)
                }
            }

            if let warning = validationWarning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.ink)
            } else if let status = shortcutStore.statusMessage {
                Label(status, systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
            }

            HStack {
                Spacer()
                Button("Reset All to Unassigned") {
                    stopRecording()
                    validationWarning = nil
                    shortcutStore.resetAllToUnassigned()
                }
                .buttonStyle(MonochromeOutlinedButtonStyle())
                .disabled(!shortcutStore.hasAnyAssignedShortcuts)
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private func shortcutRow(_ row: ShortcutGuideRow) -> some View {
        let isRecording = recordingAction == row.action
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.ink)
                Text(row.appArea)
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryInk)
            }

            Spacer(minLength: 8)

            Text(isRecording ? "Press keys…" : row.bindingDisplay)
                .font(.system(.caption, design: .monospaced).weight(row.isAssigned || isRecording ? .semibold : .regular))
                .monochromeBadge(filled: isRecording)
                .accessibilityLabel(
                    isRecording
                        ? "Recording shortcut for \(row.title)"
                        : "\(row.title) shortcut: \(row.binding?.accessibilityDescription ?? "Not assigned")"
                )

            Button(isRecording ? "Cancel" : "Record") {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording(for: row.action)
                }
            }
            .buttonStyle(MonochromeOutlinedButtonStyle())
            .accessibilityLabel(isRecording ? "Cancel recording for \(row.title)" : "Record shortcut for \(row.title)")

            Button("Clear") {
                if isRecording {
                    stopRecording()
                }
                validationWarning = nil
                shortcutStore.clear(action: row.action)
            }
            .buttonStyle(MonochromeOutlinedButtonStyle())
            .disabled(!row.isAssigned)
            .accessibilityLabel("Clear shortcut for \(row.title)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .monochromeCard(cornerRadius: 8)
    }

    private func startRecording(for action: AppShortcutAction) {
        stopRecording()
        recordingAction = action
        validationWarning = nil

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let hasModifiers = flags.contains(.command) || flags.contains(.option) || flags.contains(.control)

            // Bare Escape cancels recording cleanly.
            if event.keyCode == 53 && !hasModifiers {
                Task { @MainActor in
                    stopRecording()
                    validationWarning = nil
                }
                return nil
            }

            if let binding = ShortcutBinding.from(keyDownEvent: event) {
                Task { @MainActor in
                    validationWarning = nil
                    shortcutStore.assign(binding, to: action)
                    stopRecording()
                }
            } else {
                Task { @MainActor in
                    validationWarning = "Include ⌘, ⌥, or ⌃ (or use F1–F12) for \(action.displayTitle). Press Esc to cancel."
                }
            }
            return nil
        }
    }

    private func stopRecording() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        recordingAction = nil
    }
}
#endif
