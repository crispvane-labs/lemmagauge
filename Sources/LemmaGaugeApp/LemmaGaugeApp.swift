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
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.enforceMenuBarLayout()
            }
        }
        NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.enforceMenuBarLayout()
            }
        }
        scheduleTopLevelMenuBarSort()
    }

    /// Enforces menu bar layout:
    /// 1. Removes the SwiftUI auto-injected `Settings…` item under the App Name menu (`LemmaGauge`)
    ///    without deleting the Settings scene or `Settings -> Open Settings… (⌘,)`.
    /// 2. Sorts all top-level menu bar items on the same row as `Help` strictly alphabetically,
    ///    keeping the leftmost App Name menu (`LemmaGauge`) at index 0 and preserving macOS Help/Window menus.
    func scheduleTopLevelMenuBarSort() {
        Task { @MainActor in
            for delayMs in [100, 300, 700] {
                try? await Task.sleep(for: .milliseconds(delayMs))
                enforceMenuBarLayout()
            }
        }
    }

    func enforceMenuBarLayout() {
        removeDuplicateSettingsUnderAppMenu()
        sortTopLevelMenusAlphabetically()
    }

    private func removeDuplicateSettingsUnderAppMenu() {
        guard let appMenu = NSApplication.shared.mainMenu?.items.first?.submenu else { return }
        let indicesToRemove = appMenu.items.enumerated().compactMap { index, item -> Int? in
            let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if title == "settings…" || title == "settings..." || title == "preferences…" || title == "preferences..." {
                return index
            }
            return nil
        }
        for index in indicesToRemove.reversed() {
            appMenu.removeItem(at: index)
        }
        // Clean up any consecutive separators left behind
        var i = 0
        while i + 1 < appMenu.items.count {
            if appMenu.items[i].isSeparatorItem && appMenu.items[i + 1].isSeparatorItem {
                appMenu.removeItem(at: i + 1)
            } else {
                i += 1
            }
        }
    }

    func sortTopLevelMenusAlphabetically() {
        guard let mainMenu = NSApplication.shared.mainMenu, mainMenu.items.count > 2 else {
            return
        }

        let currentTitles = mainMenu.items.map(\.title)
        let targetTitles = MenuBarTopLevelSorter.sortedTopLevelMenuTitles(currentTitles)
        guard currentTitles != targetTitles else { return }

        let savedHelpMenu = NSApplication.shared.helpMenu
        let savedWindowsMenu = NSApplication.shared.windowsMenu

        let peerItems = Array(mainMenu.items.dropFirst())
        let sortedPeerItems = peerItems.sorted {
            $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }

        for item in peerItems {
            mainMenu.removeItem(item)
        }
        for item in sortedPeerItems {
            mainMenu.addItem(item)
        }

        if let savedHelpMenu {
            NSApplication.shared.helpMenu = savedHelpMenu
        }
        if let savedWindowsMenu {
            NSApplication.shared.windowsMenu = savedWindowsMenu
        }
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
    static let helpWindowID = "help-viewer"

    @NSApplicationDelegateAdaptor(LemmaGaugeAppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openURL) private var openURL

    @State private var viewModel = LemmaGaugeViewModel()
    @State private var captureCoordinator = SelectionCaptureCoordinator()
    @State private var geminiSettings = GeminiSettingsController()
    @State private var helpState = HelpViewerState()

    @AppStorage("showWordCountWidget") private var showWordCountWidget = true
    @AppStorage("showCharacterCountWidget") private var showCharacterCountWidget = true
    @AppStorage("characterCountMode") private var storedCharModeRaw = CharacterCountMode.includingWhitespace.rawValue
    @AppStorage("enableAccessibilityTracking") private var enableAccessibilityTracking = true
    @AppStorage("enableOptInClipboardWatch") private var enableOptInClipboardWatch = false
    @AppStorage("geminiSelectedModel") private var storedGeminiModelRaw = GeminiFreeModel.gemini35FlashLite.rawValue
    @AppStorage("geminiCustomModelID") private var storedCustomModelID = ""
    @AppStorage("geminiAIConsentAccepted") private var storedAIConsentAccepted = false
    @AppStorage("appAppearanceMode") private var storedAppearanceModeRaw = AppAppearanceMode.system.rawValue

    private var appearanceMode: AppAppearanceMode {
        AppAppearanceMode(rawValue: storedAppearanceModeRaw) ?? .system
    }

    private var preferredColorScheme: ColorScheme? {
        switch appearanceMode {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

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
                appDelegate.scheduleTopLevelMenuBarSort()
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
            .onChange(of: storedAppearanceModeRaw) { _, _ in
                applyAppAppearance()
            }
            .preferredColorScheme(preferredColorScheme)
        }
        .defaultSize(width: 680, height: 660)
        .commands {
            // Keep "About LemmaGauge" under the App Name menu opening the full About view
            CommandGroup(replacing: .appInfo) {
                Button("About LemmaGauge") {
                    openHelpTopic("about-lemmagauge")
                }
            }

            // Remove Settings from under the App Name menu ("LemmaGauge")
            CommandGroup(replacing: .appSettings) {
                EmptyView()
            }

            // Top-level "Settings" menu on the same row as "Help" (sorted alphabetically with peer menus)
            CommandMenu("Settings") {
                SettingsLink {
                    Text("Open Settings…")
                }
                .keyboardShortcut(",", modifiers: .command)
            }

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

            // App Menu Bar: Help Section
            // macOS renders its native Help Search box at the very top automatically;
            // Search Help… is fixed as the top custom item, followed by the 7 Help items sorted alphabetically.
            // ("About LemmaGauge" lives in the App Name menu while remaining searchable in HelpCatalog.)
            CommandGroup(replacing: .help) {
                Button("Search Help…") {
                    openHelpSearch()
                }
                .keyboardShortcut("?", modifiers: [.command, .shift])

                Divider()

                // 1. Features and Usage guide
                Menu(HelpMenuItem.featuresAndUsageGuide.title) {
                    Button("Quick Start & Menu Bar Widgets") {
                        openHelpTopic("features-quickstart")
                    }
                    Button("Live Highlighting & Sandbox Modes") {
                        openHelpTopic("features-capture-modes")
                    }
                    Button("Alphabetical 11-Category Report Guide") {
                        openHelpTopic("features-11-categories")
                    }
                    Button("BYOK Gemini Free API Setup") {
                        openHelpTopic("features-gemini-setup")
                    }
                }

                // 3. Insert Search Operator
                Menu(HelpMenuItem.insertSearchOperator.title) {
                    ForEach(ReportSearchOperator.allCases) { op in
                        Button(op.menuTitle) {
                            viewModel.insertSearchOperator(op)
                            openAndFocusMainWindow()
                        }
                    }
                    Divider()
                    Button("Clear Search Filter") {
                        viewModel.clearSearchQuery()
                        openAndFocusMainWindow()
                    }
                }

                // 4. Legal & Licenses
                Menu(HelpMenuItem.legalAndLicenses.title) {
                    Button("MIT Software License") {
                        openHelpTopic("legal-mit-license")
                    }
                    Button("Trademark & Brand Notice") {
                        openHelpTopic("legal-trademark-notice")
                    }
                    Button("Australian Consumer Law & Statutory Rights") {
                        openHelpTopic("legal-acl-rights")
                    }
                }

                // 5. Privacy & Security
                Menu(HelpMenuItem.privacyAndSecurity.title) {
                    Button("Zero-PII Local-First Architecture") {
                        openHelpTopic("privacy-zero-pii")
                    }
                    Button("Sensitive App & Password Protection") {
                        openHelpTopic("privacy-sensitive-filter")
                    }
                    Button("EU CRA Vulnerability Disclosure") {
                        openHelpTopic("privacy-eu-cra")
                    }
                    Divider()
                    Button("Open Hosted Privacy Policy…") {
                        if let url = URL(string: "https://www.curatedtech.au/p/lemmagauge-privacy-policy.html") {
                            openURL(url)
                        }
                    }
                }

                // 6. Report a Concern
                Menu(HelpMenuItem.reportAConcern.title) {
                    Button("Report a Bug or UX Issue…") {
                        if let url = URL(string: "https://github.com/crispvane-labs/lemmagauge/issues") {
                            openURL(url)
                        }
                    }
                    Button("Report a Security Vulnerability (Private)…") {
                        if let url = URL(string: "https://github.com/crispvane-labs/lemmagauge/security/advisories/new") {
                            openURL(url)
                        }
                    }
                    Divider()
                    Button("Copy Diagnostic Summary (Zero-PII)") {
                        copyZeroPIIDiagnostics()
                    }
                }

                // 7. Search Operator & Command Reference
                Button(HelpMenuItem.searchOperatorAndCommandReference.title) {
                    openHelpTopic("search-operator-reference")
                }

                // 8. Third Party Notices & Consent
                Menu(HelpMenuItem.thirdPartyNoticesAndConsent.title) {
                    Button("Third-Party Notices & SBOM") {
                        openHelpTopic("third-party-notices")
                    }
                    Button("Apple Guideline 5.1.2(i) AI Consent Disclosure") {
                        openHelpTopic("third-party-ai-consent")
                    }
                }
            }
        }

        // Single Searchable Help Viewer Window
        Window("LemmaGauge Help", id: Self.helpWindowID) {
            HelpViewerWindow(helpState: helpState)
                .preferredColorScheme(preferredColorScheme)
        }
        .defaultSize(width: 720, height: 500)

        // Menu Bar Widget 1: Dynamic Live Word Count
        MenuBarExtra(isInserted: $showWordCountWidget) {
            MenuBarWidgetPopover(
                viewModel: viewModel,
                showWordCountWidget: $showWordCountWidget,
                showCharacterCountWidget: $showCharacterCountWidget,
                onOpenMainWindow: openAndFocusMainWindow
            )
            .preferredColorScheme(preferredColorScheme)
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
            .preferredColorScheme(preferredColorScheme)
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
                storedAppearanceModeRaw: $storedAppearanceModeRaw,
                captureCoordinator: captureCoordinator,
                geminiSettings: geminiSettings
            )
            .preferredColorScheme(preferredColorScheme)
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
        applyAppAppearance()
    }

    private func applyAppAppearance() {
        switch appearanceMode {
        case .system:
            NSApplication.shared.appearance = nil
        case .light:
            NSApplication.shared.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func toggleLightDarkMode() {
        let effective = NSApplication.shared.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        let currentIsDark = (effective == .darkAqua)
        let nextMode = appearanceMode.toggledLightDark(currentSystemIsDark: currentIsDark)
        storedAppearanceModeRaw = nextMode.rawValue
        applyAppAppearance()
    }

    private func openAndFocusMainWindow() {
        openWindow(id: Self.mainWindowID)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    private func openHelpTopic(_ topicID: String) {
        helpState.openTopic(topicID)
        openWindow(id: Self.helpWindowID)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    private func openHelpSearch() {
        helpState.openSearch()
        openWindow(id: Self.helpWindowID)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    private func copyReportToPasteboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(viewModel.report.formattedNumberedReport(), forType: .string)
    }

    private func copyZeroPIIDiagnostics() {
        #if MAC_APP_STORE
        let channel = "Mac App Store (App Sandbox)"
        #else
        let channel = "Direct Notarized (Hardened Runtime)"
        #endif
        let summary = ZeroPIIDiagnosticBuilder.build(
            channel: channel,
            aiReadiness: geminiSettings.readinessSummary,
            isLiveCapturePaused: viewModel.isLiveCapturePaused
        )
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(summary, forType: .string)
    }
}
#endif
