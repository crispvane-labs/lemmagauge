#if os(macOS)
import LemmaGaugeCore
import SwiftUI

struct SettingsView: View {
    @Binding var showWordCountWidget: Bool
    @Binding var showCharacterCountWidget: Bool
    @Binding var storedCharModeRaw: String
    @Binding var enableAccessibilityTracking: Bool
    @Binding var enableOptInClipboardWatch: Bool
    let captureCoordinator: SelectionCaptureCoordinator

    var body: some View {
        Form {
            Section("Menu Bar Widgets") {
                Toggle("Show Word Count Widget (W)", isOn: $showWordCountWidget)
                Toggle("Show Character Count Widget (C)", isOn: $showCharacterCountWidget)
            }

            Section("Counting Rules") {
                Picker("Character Count Mode", selection: $storedCharModeRaw) {
                    Text("Including Spaces & Newlines")
                        .tag(CharacterCountMode.includingWhitespace.rawValue)
                    Text("Excluding Spaces & Newlines")
                        .tag(CharacterCountMode.excludingWhitespace.rawValue)
                }
                .pickerStyle(.radioGroup)
            }

            Section("Live Text Capture & Privacy Guards") {
                #if !MAC_APP_STORE
                Toggle("Live Highlight Tracking (Accessibility API)", isOn: $enableAccessibilityTracking)
                HStack {
                    Text("Accessibility Permission")
                    Spacer()
                    if captureCoordinator.isAccessibilityTrusted {
                        Label("Granted", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("Grant Access…") {
                            captureCoordinator.requestAccessibilityPermission()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                #endif

                Toggle("Opt-In Clipboard Watch (Sandbox-Safe Fallback)", isOn: $enableOptInClipboardWatch)

                Text("Password managers (Passwords, Keychain Access, 1Password, Bitwarden, KeePassXC), Terminal, macOS Secure Input, and concealed clipboard items are automatically blocked.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 360)
        .padding(8)
    }
}
#endif
