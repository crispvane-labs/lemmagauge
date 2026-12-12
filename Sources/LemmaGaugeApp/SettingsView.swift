#if os(macOS)
import LemmaGaugeCore
import SwiftUI

struct SettingsView: View {
    @Binding var showWordCountWidget: Bool
    @Binding var showCharacterCountWidget: Bool
    @Binding var storedCharModeRaw: String
    @Binding var enableAccessibilityTracking: Bool
    @Binding var enableOptInClipboardWatch: Bool
    @Binding var storedGeminiModelRaw: String
    @Binding var storedCustomModelID: String
    @Binding var storedAIConsentAccepted: Bool

    let captureCoordinator: SelectionCaptureCoordinator
    let geminiSettings: GeminiSettingsController

    @State private var apiKeyInput: String = ""
    @State private var showConsentSheet: Bool = false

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

            Section("Gemini Free AI Analysis (Bring Your Own Key)") {
                HStack {
                    Text("AI Status")
                    Spacer()
                    Text(geminiSettings.readinessSummary)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            (geminiSettings.isAIAnalysisEnabled ? Color.green : Color.secondary).opacity(0.16),
                            in: Capsule()
                        )
                        .foregroundStyle(geminiSettings.isAIAnalysisEnabled ? .green : .secondary)
                }

                if let preview = geminiSettings.maskedKeyPreview {
                    HStack {
                        Text("Stored Keychain Key")
                        Spacer()
                        Text(preview)
                            .font(.system(.body, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Button("Delete", role: .destructive) {
                            geminiSettings.deleteAPIKey()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                HStack(spacing: 8) {
                    SecureField("Paste Gemini Free API key", text: $apiKeyInput)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Gemini Free API key")
                    Button("Save to Keychain") {
                        if geminiSettings.saveAPIKey(apiKeyInput) {
                            apiKeyInput = ""
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Picker("Free Gemini Model", selection: $storedGeminiModelRaw) {
                    ForEach(GeminiFreeModel.allCases) { model in
                        Text(model.displayName).tag(model.rawValue)
                    }
                }

                if storedGeminiModelRaw == GeminiFreeModel.custom.rawValue {
                    TextField("Custom model ID (e.g., gemini-3.5-flash-lite)", text: $storedCustomModelID)
                        .textFieldStyle(.roundedBorder)
                }

                HStack {
                    Text("Third-Party AI Data Consent")
                    Spacer()
                    if geminiSettings.consentState.hasAcceptedThirdPartyAIConsent {
                        Label("Opted In", systemImage: "checkmark.shield.fill")
                            .foregroundStyle(.green)
                        Button("Revoke") {
                            geminiSettings.revokeConsent()
                            storedAIConsentAccepted = false
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    } else {
                        Button("Review & Enable Consent…") {
                            showConsentSheet = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                if let feedback = geminiSettings.statusFeedback {
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(geminiSettings.isErrorFeedback ? .red : .secondary)
                }
            }

            Section("About, Privacy & Support") {
                HStack {
                    Text("Privacy Policy")
                    Spacer()
                    Link(
                        "View Privacy Policy",
                        destination: URL(string: "https://www.curatedtech.au/p/lemmagauge-privacy-policy.html")!
                    )
                }
                HStack {
                    Text("Support & Security")
                    Spacer()
                    Link(
                        "Report an Issue or Vulnerability",
                        destination: URL(string: "https://github.com/crispvane-labs/lemmagauge/issues")!
                    )
                }
                Text("LemmaGauge operates locally with zero developer telemetry or analytics. Deep AI linguistic analysis is strictly optional, advisory-only, and labeled on-screen.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 640)
        .padding(8)
        .sheet(isPresented: $showConsentSheet) {
            AIConsentSheet(
                onAccept: {
                    geminiSettings.grantConsent()
                    storedAIConsentAccepted = true
                    showConsentSheet = false
                },
                onDecline: {
                    geminiSettings.revokeConsent()
                    storedAIConsentAccepted = false
                    showConsentSheet = false
                }
            )
        }
    }
}
#endif
