#if os(macOS)
import LemmaGaugeCore
import SwiftUI

struct SettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var showWordCountWidget: Bool
    @Binding var showCharacterCountWidget: Bool
    @Binding var storedCharModeRaw: String
    @Binding var enableAccessibilityTracking: Bool
    @Binding var enableOptInClipboardWatch: Bool
    @Binding var storedGeminiModelRaw: String
    @Binding var storedCustomModelID: String
    @Binding var storedAIConsentAccepted: Bool
    @Binding var storedAIConsentVersion: String
    @Binding var storedAIConsentTimestamp: Double
    @Binding var storedAppearanceModeRaw: String

    let captureCoordinator: SelectionCaptureCoordinator
    let geminiSettings: GeminiSettingsController
    let shortcutStore: ShortcutPreferencesStore

    @State private var apiKeyInput: String = ""
    @State private var showConsentSheet: Bool = false

    private var palette: MonochromePalette {
        MonochromePalette(colorScheme: colorScheme)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                settingsCard(title: "Appearance (Switch Light/Dark modes)") {
                    Picker("Color Scheme", selection: $storedAppearanceModeRaw) {
                        ForEach(AppAppearanceMode.allCases) { mode in
                            Text(mode.displayTitle).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                settingsCard(title: "Menu Bar Widgets") {
                    Toggle("Show Word Count Widget (W)", isOn: $showWordCountWidget)
                    Toggle("Show Character Count Widget (C)", isOn: $showCharacterCountWidget)
                }

                settingsCard(title: "Counting Rules") {
                    Picker("Character Count Mode", selection: $storedCharModeRaw) {
                        Text("Including Spaces & Newlines")
                            .tag(CharacterCountMode.includingWhitespace.rawValue)
                        Text("Excluding Spaces & Newlines")
                            .tag(CharacterCountMode.excludingWhitespace.rawValue)
                    }
                    .pickerStyle(.radioGroup)
                }

                settingsCard(title: "Live Text Capture & Privacy Guards") {
                    #if !MAC_APP_STORE
                    Toggle("Live Highlight Tracking (Accessibility API)", isOn: $enableAccessibilityTracking)
                    HStack {
                        Text("Accessibility Permission")
                        Spacer()
                        if captureCoordinator.isAccessibilityTrusted {
                            Label("Granted", systemImage: "checkmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .monochromeBadge(filled: true)
                        } else {
                            Button("Grant Access…") {
                                captureCoordinator.requestAccessibilityPermission()
                            }
                            .buttonStyle(MonochromeOutlinedButtonStyle())
                        }
                    }
                    #endif

                    Toggle("Opt-In Clipboard Watch (Sandbox-Safe Fallback)", isOn: $enableOptInClipboardWatch)

                    Text("Password managers (Passwords, Keychain Access, 1Password, Bitwarden, KeePassXC), Terminal, macOS Secure Input, and concealed clipboard items are automatically blocked.")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                }

                settingsCard(title: "Gemini Free AI Analysis (Bring Your Own Key)") {
                    HStack {
                        Text("AI Status")
                        Spacer()
                        Text(geminiSettings.readinessSummary)
                            .font(.caption.weight(.semibold))
                            .monochromeBadge(filled: geminiSettings.isAIAnalysisEnabled)
                    }

                    if let preview = geminiSettings.maskedKeyPreview {
                        HStack {
                            Text("Stored Keychain Key")
                            Spacer()
                            Text(preview)
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(palette.secondaryInk)
                            Button("Delete") {
                                geminiSettings.deleteAPIKey()
                            }
                            .buttonStyle(MonochromeOutlinedButtonStyle())
                        }
                    }

                    HStack(spacing: 8) {
                        SecureField("Paste Gemini Free API key", text: $apiKeyInput)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .monochromeInputOutline(cornerRadius: 8)
                            .accessibilityLabel("Gemini Free API key")
                        Button("Save to Keychain") {
                            if geminiSettings.saveAPIKey(apiKeyInput) {
                                apiKeyInput = ""
                            }
                        }
                        .buttonStyle(MonochromePrimaryButtonStyle())
                        .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    Picker("Free Gemini Model", selection: $storedGeminiModelRaw) {
                        ForEach(GeminiFreeModel.allCases) { model in
                            Text(model.displayName).tag(model.rawValue)
                        }
                    }

                    if storedGeminiModelRaw == GeminiFreeModel.custom.rawValue {
                        TextField("Custom model ID (e.g., gemini-3.5-flash-lite)", text: $storedCustomModelID)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .monochromeInputOutline(cornerRadius: 8)
                            .accessibilityLabel("Custom Gemini model ID")
                        if geminiSettings.isCustomModelIDInvalid {
                            Label(
                                "Model IDs may contain only letters, digits, hyphens, dots, and underscores. Using the default model until this is corrected.",
                                systemImage: "exclamationmark.triangle.fill"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.ink)
                        }
                    }

                    HStack {
                        Text("Third-Party AI Data Consent")
                        Spacer()
                        if geminiSettings.consentState.isValidForCurrentDisclosure {
                            Label("Opted In", systemImage: "checkmark.shield.fill")
                                .font(.caption.weight(.semibold))
                                .monochromeBadge(filled: true)
                            Button("Revoke") {
                                persistConsentRevocation()
                            }
                            .buttonStyle(MonochromeOutlinedButtonStyle())
                        } else {
                            Button("Review & Enable Consent…") {
                                showConsentSheet = true
                            }
                            .buttonStyle(MonochromeOutlinedButtonStyle())
                        }
                    }

                    if let feedback = geminiSettings.statusFeedback {
                        Label(
                            feedback,
                            systemImage: geminiSettings.isErrorFeedback ? "exclamationmark.triangle.fill" : "info.circle"
                        )
                        .font(.caption.weight(geminiSettings.isErrorFeedback ? .semibold : .regular))
                        .foregroundStyle(palette.ink)
                    }
                }

                settingsCard(title: "Shortcut Keys (Alphabetical)") {
                    ShortcutKeysSettingsEditor(shortcutStore: shortcutStore)
                }
            }
            .padding(18)
        }
        .background(palette.surface)
        .foregroundStyle(palette.ink)
        .tint(palette.ink)
        .frame(width: 600, height: 640)
        .sheet(isPresented: $showConsentSheet) {
            AIConsentSheet(
                onAccept: {
                    persistConsentGrant()
                    showConsentSheet = false
                },
                onDecline: {
                    persistConsentRevocation()
                    showConsentSheet = false
                }
            )
        }
    }

    /// Records consent together with the disclosure version shown and the moment it was given.
    /// The "accepted" flag is written last so a partially written record can never read as valid consent.
    private func persistConsentGrant() {
        let grantedAt = Date()
        geminiSettings.grantConsent(at: grantedAt)
        storedAIConsentVersion = AIConsentState.currentDisclosureVersion
        storedAIConsentTimestamp = grantedAt.timeIntervalSince1970
        storedAIConsentAccepted = true
    }

    /// The "accepted" flag is cleared first, then the rest of the record.
    private func persistConsentRevocation() {
        storedAIConsentAccepted = false
        storedAIConsentVersion = ""
        storedAIConsentTimestamp = 0
        geminiSettings.revokeConsent()
    }

    private func settingsCard<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(palette.ink)
            Rectangle()
                .fill(palette.outline)
                .frame(height: 1)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .monochromeCard(cornerRadius: 12)
    }
}
#endif
