#if os(macOS)
import AppKit
import LemmaGaugeCore
import SwiftUI

/// Handles macOS Dock icon clicks to reopen the single main window when closed ("Invisible Window" rule).
@MainActor
final class LemmaGaugeAppDelegate: NSObject, NSApplicationDelegate {
    var onReopenMainWindow: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            onReopenMainWindow?()
        }
        NSApplication.shared.activate(ignoringOtherApps: true)
        return true
    }
}

@main
struct LemmaGaugeApp: App {
    static let mainWindowID = "main-report"

    @NSApplicationDelegateAdaptor(LemmaGaugeAppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    @State private var viewModel = LemmaGaugeViewModel()
    @State private var captureCoordinator = SelectionCaptureCoordinator()
    @State private var geminiSettings = GeminiSettingsController()

    @AppStorage("showWordCountWidget") private var showWordCountWidget = true
    @AppStorage("showCharacterCountWidget") private var showCharacterCountWidget = true
    @AppStorage("characterCountMode") private var storedCharModeRaw = CharacterCountMode.includingWhitespace.rawValue
    @AppStorage("enableAccessibilityTracking") private var enableAccessibilityTracking = true
    @AppStorage("enableOptInClipboardWatch") private var enableOptInClipboardWatch = false
    @AppStorage("geminiSelectedModel") private var storedGeminiModelRaw = GeminiFreeModel.gemini35FlashLite.rawValue
    @AppStorage("geminiCustomModelID") private var storedCustomModelID = ""
    @AppStorage("geminiAIConsentAccepted") private var storedAIConsentAccepted = false

    var body: some Scene {
        // Single Main Report Window
        Window("LemmaGauge", id: Self.mainWindowID) {
            MainReportView(
                viewModel: viewModel,
                captureCoordinator: captureCoordinator,
                geminiSettings: geminiSettings
            )
            .onAppear {
                syncPreferencesToModels()
                viewModel.attachGeminiSettings(geminiSettings)
                captureCoordinator.attach(to: viewModel)
                appDelegate.onReopenMainWindow = { [openWindow] in
                    openWindow(id: Self.mainWindowID)
                }
            }
            .onChange(of: showWordCountWidget) { _, newValue in
                viewModel.showWordCountWidget = newValue
            }
            .onChange(of: showCharacterCountWidget) { _, newValue in
                viewModel.showCharacterCountWidget = newValue
            }
            .onChange(of: storedCharModeRaw) { _, newValue in
                if let mode = CharacterCountMode(rawValue: newValue) {
                    viewModel.characterCountMode = mode
                }
            }
            .onChange(of: enableAccessibilityTracking) { _, newValue in
                captureCoordinator.enableAccessibilityTracking = newValue
            }
            .onChange(of: enableOptInClipboardWatch) { _, newValue in
                captureCoordinator.enableOptInClipboardWatch = newValue
            }
            .onChange(of: storedGeminiModelRaw) { _, newValue in
                if let model = GeminiFreeModel(rawValue: newValue) {
                    geminiSettings.selectedModel = model
                }
            }
            .onChange(of: storedCustomModelID) { _, newValue in
                geminiSettings.customModelID = newValue
            }
        }
        .defaultSize(width: 680, height: 640)
        .commands {
            CommandGroup(after: .windowList) {
                Button("Show LemmaGauge Report") {
                    openAndFocusMainWindow()
                }
                .keyboardShortcut("0", modifiers: .command)
            }
            CommandGroup(after: .pasteboard) {
                Button("Copy Numbered Report") {
                    copyReportToPasteboard()
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])
            }
        }

        // Menu Bar Widget 1: Dynamic Live Word Count
        MenuBarExtra(isInserted: $showWordCountWidget) {
            MenuBarWidgetPopover(
                viewModel: viewModel,
                showWordCountWidget: $showWordCountWidget,
                showCharacterCountWidget: $showCharacterCountWidget,
                onOpenMainWindow: openAndFocusMainWindow
            )
        } label: {
            Text(viewModel.wordWidgetLabel)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .accessibilityLabel(viewModel.wordWidgetAccessibilityLabel)
        }
        .menuBarExtraStyle(.window)

        // Menu Bar Widget 2: Dynamic Live Character Count
        MenuBarExtra(isInserted: $showCharacterCountWidget) {
            MenuBarWidgetPopover(
                viewModel: viewModel,
                showWordCountWidget: $showWordCountWidget,
                showCharacterCountWidget: $showCharacterCountWidget,
                onOpenMainWindow: openAndFocusMainWindow
            )
        } label: {
            Text(viewModel.characterWidgetLabel)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .accessibilityLabel(viewModel.characterWidgetAccessibilityLabel)
        }
        .menuBarExtraStyle(.window)

        // App Settings Scene (Cmd + ,)
        Settings {
            SettingsView(
                showWordCountWidget: $showWordCountWidget,
                showCharacterCountWidget: $showCharacterCountWidget,
                storedCharModeRaw: $storedCharModeRaw,
                enableAccessibilityTracking: $enableAccessibilityTracking,
                enableOptInClipboardWatch: $enableOptInClipboardWatch,
                storedGeminiModelRaw: $storedGeminiModelRaw,
                storedCustomModelID: $storedCustomModelID,
                storedAIConsentAccepted: $storedAIConsentAccepted,
                captureCoordinator: captureCoordinator,
                geminiSettings: geminiSettings
            )
        }
    }

    private func syncPreferencesToModels() {
        viewModel.showWordCountWidget = showWordCountWidget
        viewModel.showCharacterCountWidget = showCharacterCountWidget
        if let mode = CharacterCountMode(rawValue: storedCharModeRaw) {
            viewModel.characterCountMode = mode
        }
        captureCoordinator.enableAccessibilityTracking = enableAccessibilityTracking
        captureCoordinator.enableOptInClipboardWatch = enableOptInClipboardWatch
        if let model = GeminiFreeModel(rawValue: storedGeminiModelRaw) {
            geminiSettings.selectedModel = model
        }
        geminiSettings.customModelID = storedCustomModelID
        geminiSettings.consentState = AIConsentState(
            hasAcceptedThirdPartyAIConsent: storedAIConsentAccepted,
            consentTimestamp: storedAIConsentAccepted ? Date() : nil
        )
    }

    private func openAndFocusMainWindow() {
        openWindow(id: Self.mainWindowID)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    private func copyReportToPasteboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(viewModel.report.formattedNumberedReport(), forType: .string)
    }
}
#endif
