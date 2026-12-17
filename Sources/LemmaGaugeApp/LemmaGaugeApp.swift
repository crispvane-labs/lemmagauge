#if os(macOS)
import AppKit
import LemmaGaugeCore
import SwiftUI

/// `UserDefaults` keys shared by `@AppStorage` properties and `AppRuntime`.
enum PreferenceKey {
    static let showWordCountWidget = "showWordCountWidget"
    static let showCharacterCountWidget = "showCharacterCountWidget"
    static let characterCountMode = "characterCountMode"
    static let enableAccessibilityTracking = "enableAccessibilityTracking"
    static let enableOptInClipboardWatch = "enableOptInClipboardWatch"
    static let geminiSelectedModel = "geminiSelectedModel"
    static let geminiCustomModelID = "geminiCustomModelID"
    static let geminiAIConsentAccepted = "geminiAIConsentAccepted"
    static let geminiAIConsentVersion = "geminiAIConsentVersion"
    static let geminiAIConsentTimestamp = "geminiAIConsentTimestamp"
    static let appAppearanceMode = "appAppearanceMode"
    static let customShortcutBindings = "customShortcutBindings"
}

extension Notification.Name {
    static let lemmaGaugeFocusReportSearch = Notification.Name("com.crispvanelabs.lemmagauge.focusReportSearch")
}

/// Owns the long-lived models and keeps them in sync with persisted preferences for the whole process
/// lifetime.
///
/// The wiring used to live in `.onAppear` / `.onChange` modifiers on the main report window. Those only run
/// while that window exists, so with the window closed (the app keeps running in the menu bar) a privacy
/// switch flipped in Settings, such as turning Clipboard Watch off, was saved but never reached the capture
/// coordinator. `AppRuntime` starts from the app delegate and observes `UserDefaults` directly instead.
@MainActor
final class AppRuntime {
    static let shared = AppRuntime()

    let viewModel = LemmaGaugeViewModel()
    let captureCoordinator = SelectionCaptureCoordinator()
    let geminiSettings = GeminiSettingsController()
    let shortcutStore = ShortcutPreferencesStore { json in
        UserDefaults.standard.set(json, forKey: PreferenceKey.customShortcutBindings)
    }

    private var defaultsObserver: (any NSObjectProtocol)?
    private var isStarted = false

    private init() {}

    func start() {
        guard !isStarted else { return }
        isStarted = true
        syncFromDefaults()
        viewModel.attachGeminiSettings(geminiSettings)
        captureCoordinator.attach(to: viewModel)
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: UserDefaults.standard,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.syncFromDefaults()
            }
        }
    }

    /// Idempotent: every property is only assigned when its value actually changed.
    func syncFromDefaults() {
        let defaults = UserDefaults.standard

        func bool(_ key: String, default defaultValue: Bool) -> Bool {
            defaults.object(forKey: key) == nil ? defaultValue : defaults.bool(forKey: key)
        }

        let showWords = bool(PreferenceKey.showWordCountWidget, default: true)
        if viewModel.showWordCountWidget != showWords { viewModel.showWordCountWidget = showWords }

        let showCharacters = bool(PreferenceKey.showCharacterCountWidget, default: true)
        if viewModel.showCharacterCountWidget != showCharacters { viewModel.showCharacterCountWidget = showCharacters }

        if let raw = defaults.string(forKey: PreferenceKey.characterCountMode),
           let mode = CharacterCountMode(rawValue: raw),
           viewModel.characterCountMode != mode {
            viewModel.characterCountMode = mode
        }

        captureCoordinator.enableAccessibilityTracking = bool(PreferenceKey.enableAccessibilityTracking, default: true)
        captureCoordinator.enableOptInClipboardWatch = bool(PreferenceKey.enableOptInClipboardWatch, default: false)

        if let raw = defaults.string(forKey: PreferenceKey.geminiSelectedModel),
           let model = GeminiFreeModel(rawValue: raw),
           geminiSettings.selectedModel != model {
            geminiSettings.selectedModel = model
        }
        let customModelID = defaults.string(forKey: PreferenceKey.geminiCustomModelID) ?? ""
        if geminiSettings.customModelID != customModelID { geminiSettings.customModelID = customModelID }

        // Consent is restored with its real timestamp and only for the disclosure version the user accepted.
        let storedTimestamp = defaults.double(forKey: PreferenceKey.geminiAIConsentTimestamp)
        let restoredConsent = AIConsentState.restored(
            accepted: defaults.bool(forKey: PreferenceKey.geminiAIConsentAccepted),
            version: defaults.string(forKey: PreferenceKey.geminiAIConsentVersion),
            timestamp: storedTimestamp > 0 ? Date(timeIntervalSince1970: storedTimestamp) : nil
        )
        if geminiSettings.consentState != restoredConsent { geminiSettings.consentState = restoredConsent }

        shortcutStore.load(fromJSON: defaults.string(forKey: PreferenceKey.customShortcutBindings))
        applyAppAppearance()
    }

    private func applyAppAppearance() {
        let raw = UserDefaults.standard.string(forKey: PreferenceKey.appAppearanceMode) ?? ""
        let target: NSAppearance?
        switch AppAppearanceMode(rawValue: raw) ?? .system {
        case .system:
            target = nil
        case .light:
            target = NSAppearance(named: .aqua)
        case .dark:
            target = NSAppearance(named: .darkAqua)
        }
        if NSApplication.shared.appearance?.name != target?.name {
            NSApplication.shared.appearance = target
        }
    }
}

/// Handles macOS Dock icon clicks to reopen the single main window when closed ("Invisible Window" rule).
@MainActor
final class LemmaGaugeAppDelegate: NSObject, NSApplicationDelegate {
    var onReopenMainWindow: (() -> Void)?

    private var isEnforcingMenuBarLayout = false
    private var needsMenuBarEnforcement = false
    private var beforeWaitingObserver: CFRunLoopObserver?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.regular)
        // Wire capture, AI settings, and persisted preferences once at launch, independent of any window.
        AppRuntime.shared.start()

        let center = NotificationCenter.default
        center.addObserver(
            self,
            selector: #selector(handleMenuBarNeedsImmediateSync(_:)),
            name: NSApplication.didBecomeActiveNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(handleMenuBarNeedsImmediateSync(_:)),
            name: NSMenu.didBeginTrackingNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(handleMenuDidMutate(_:)),
            name: NSMenu.didAddItemNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(handleMenuDidMutate(_:)),
            name: NSMenu.didRemoveItemNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(handleMenuDidMutate(_:)),
            name: NSMenu.didChangeItemNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(handleWindowFocusChanged(_:)),
            name: NSWindow.didBecomeKeyNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(handleWindowFocusChanged(_:)),
            name: NSWindow.didBecomeMainNotification,
            object: nil
        )

        installBeforeWaitingMenuBarObserver()
        enforceMenuBarLayoutIfNeeded()
    }

    /// Installs a main-run-loop `.beforeWaiting` observer so any SwiftUI/AppKit `mainMenu` mutation
    /// is corrected synchronously at the end of the exact same run-loop turn (before the next frame
    /// is composited), eliminating any visible jump or delayed snap-back.
    private func installBeforeWaitingMenuBarObserver() {
        guard beforeWaitingObserver == nil else { return }
        let observer = CFRunLoopObserverCreateWithHandler(
            kCFAllocatorDefault,
            CFRunLoopActivity.beforeWaiting.rawValue,
            true,
            0
        ) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.enforceMenuBarLayoutIfNeeded()
            }
        }
        if let observer {
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
            beforeWaitingObserver = observer
        }
    }

    @objc private func handleMenuBarNeedsImmediateSync(_ notification: Notification) {
        enforceMenuBarLayoutIfNeeded()
    }

    @objc private func handleWindowFocusChanged(_ notification: Notification) {
        requestImmediateMenuBarEnforcement()
    }

    @objc private func handleMenuDidMutate(_ notification: Notification) {
        guard !isEnforcingMenuBarLayout else { return }
        guard let mutatedMenu = notification.object as? NSMenu,
              let mainMenu = NSApplication.shared.mainMenu else {
            return
        }
        let appMenu = mainMenu.items.first?.submenu
        guard mutatedMenu === mainMenu || mutatedMenu === appMenu else { return }
        requestImmediateMenuBarEnforcement()
    }

    /// Marks the menu bar for synchronous enforcement at the end of the current run-loop turn.
    func requestImmediateMenuBarEnforcement() {
        needsMenuBarEnforcement = true
        CFRunLoopWakeUp(CFRunLoopGetMain())
    }

    /// Enforces menu bar layout only when needed:
    /// 1. Removes any SwiftUI auto-injected `Settings…` item under the App Name menu (`LemmaGauge`)
    ///    without deleting the Settings scene or `Settings -> Open Settings (⌘,)`.
    /// 2. Sorts all top-level menu bar items on the same row as `Help` strictly alphabetically,
    ///    keeping the leftmost App Name menu (`LemmaGauge`) at index 0 and preserving macOS Help/Window menus.
    func enforceMenuBarLayoutIfNeeded() {
        guard !isEnforcingMenuBarLayout else { return }
        guard needsMenuBarEnforcement || isMenuBarLayoutOutOfSync() else { return }
        needsMenuBarEnforcement = false
        enforceMenuBarLayout()
    }

    private func isMenuBarLayoutOutOfSync() -> Bool {
        guard let mainMenu = NSApplication.shared.mainMenu else { return false }
        if hasDuplicateSettingsUnderAppMenu(mainMenu: mainMenu) {
            return true
        }
        let items = mainMenu.items
        guard items.count > 2 else { return false }
        for index in 1..<(items.count - 1) {
            if items[index].title.localizedCaseInsensitiveCompare(items[index + 1].title) == .orderedDescending {
                return true
            }
        }
        return false
    }

    private func hasDuplicateSettingsUnderAppMenu(mainMenu: NSMenu) -> Bool {
        guard let appMenu = mainMenu.items.first?.submenu else { return false }
        for item in appMenu.items {
            let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if title == "settings…" || title == "settings..." || title == "preferences…" || title == "preferences..." {
                return true
            }
        }
        return false
    }

    func enforceMenuBarLayout() {
        guard !isEnforcingMenuBarLayout else { return }
        isEnforcingMenuBarLayout = true
        defer { isEnforcingMenuBarLayout = false }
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
        guard !indicesToRemove.isEmpty else { return }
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
        guard !MenuBarTopLevelSorter.isAlreadySorted(currentTitles) else { return }

        let savedHelpMenu = NSApplication.shared.helpMenu
        let savedWindowsMenu = NSApplication.shared.windowsMenu

        let sortedPeerItems = Array(mainMenu.items.dropFirst()).sorted {
            $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }

        // Perform minimal in-place moves rather than tearing down every top-level Carbon MenuRef.
        for (offset, item) in sortedPeerItems.enumerated() {
            let targetIndex = offset + 1
            if mainMenu.index(of: item) != targetIndex {
                mainMenu.removeItem(item)
                mainMenu.insertItem(item, at: targetIndex)
            }
        }

        if let savedHelpMenu, NSApplication.shared.helpMenu !== savedHelpMenu {
            NSApplication.shared.helpMenu = savedHelpMenu
        }
        if let savedWindowsMenu, NSApplication.shared.windowsMenu !== savedWindowsMenu {
            NSApplication.shared.windowsMenu = savedWindowsMenu
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            if let onReopenMainWindow {
                onReopenMainWindow()
            } else if let existing = NSApplication.shared.windows.first(where: {
                $0.identifier?.rawValue.contains(LemmaGaugeApp.mainWindowID) == true
            }) {
                // Fallback when the SwiftUI scene has not handed over its openWindow action yet.
                existing.makeKeyAndOrderFront(nil)
            }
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

    private var viewModel: LemmaGaugeViewModel { AppRuntime.shared.viewModel }
    private var captureCoordinator: SelectionCaptureCoordinator { AppRuntime.shared.captureCoordinator }
    private var geminiSettings: GeminiSettingsController { AppRuntime.shared.geminiSettings }
    private var shortcutStore: ShortcutPreferencesStore { AppRuntime.shared.shortcutStore }
    @State private var helpState = HelpViewerState()

    @AppStorage(PreferenceKey.showWordCountWidget) private var showWordCountWidget = true
    @AppStorage(PreferenceKey.showCharacterCountWidget) private var showCharacterCountWidget = true
    @AppStorage(PreferenceKey.characterCountMode) private var storedCharModeRaw = CharacterCountMode.includingWhitespace.rawValue
    @AppStorage(PreferenceKey.enableAccessibilityTracking) private var enableAccessibilityTracking = true
    @AppStorage(PreferenceKey.enableOptInClipboardWatch) private var enableOptInClipboardWatch = false
    @AppStorage(PreferenceKey.geminiSelectedModel) private var storedGeminiModelRaw = GeminiFreeModel.gemini35FlashLite.rawValue
    @AppStorage(PreferenceKey.geminiCustomModelID) private var storedCustomModelID = ""
    @AppStorage(PreferenceKey.geminiAIConsentAccepted) private var storedAIConsentAccepted = false
    @AppStorage(PreferenceKey.geminiAIConsentVersion) private var storedAIConsentVersion = ""
    @AppStorage(PreferenceKey.geminiAIConsentTimestamp) private var storedAIConsentTimestamp = 0.0
    @AppStorage(PreferenceKey.appAppearanceMode) private var storedAppearanceModeRaw = AppAppearanceMode.system.rawValue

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
                // Preference syncing is owned by AppRuntime (UserDefaults observer); starting is idempotent.
                AppRuntime.shared.start()
                appDelegate.onReopenMainWindow = { [openWindow] in
                    openWindow(id: Self.mainWindowID)
                }
                appDelegate.requestImmediateMenuBarEnforcement()
            }
            .preferredColorScheme(preferredColorScheme)
        }
        .defaultSize(width: 680, height: 660)
        // Always present the report window at launch, even if it was closed when the app last quit, so the
        // app can never start with no window and no way to bring one back.
        .defaultLaunchBehavior(.presented)
        .commands {
            // Keep "About LemmaGauge" under the App Name menu opening the full About view
            CommandGroup(replacing: .appInfo) {
                Button("About LemmaGauge") {
                    openHelpTopic("about-lemmagauge")
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .aboutLemmaGauge))
            }

            // Replace default app termination item so Quit has no shortcut on vanilla install
            // and respects any custom shortcut assigned in Settings -> Shortcut Keys.
            CommandGroup(replacing: .appTermination) {
                Button("Quit LemmaGauge") {
                    NSApplication.shared.terminate(nil)
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .quitLemmaGauge))
            }

            // Remove Settings from under the App Name menu ("LemmaGauge")
            CommandGroup(replacing: .appSettings) {
                EmptyView()
            }

            // Top-level "Settings" menu on the same row as "Help" (sorted alphabetically with peer menus)
            CommandMenu("Settings") {
                SettingsLink {
                    Text("Open Settings")
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .openSettings))
            }

            CommandGroup(after: .windowList) {
                Button("Show LemmaGauge Report") {
                    openAndFocusMainWindow()
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .showLemmaGaugeReport))
            }
            CommandGroup(after: .pasteboard) {
                Button("Copy Numbered Report") {
                    copyReportToPasteboard()
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .copyNumberedReport))

                Button("Focus Report Search") {
                    openAndFocusMainWindow()
                    NotificationCenter.default.post(name: .lemmaGaugeFocusReportSearch, object: nil)
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .focusReportSearch))

                Button(viewModel.isLiveCapturePaused ? "Resume Live Capture" : "Pause Live Capture") {
                    viewModel.isLiveCapturePaused.toggle()
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .pauseOrResumeLiveCapture))
            }

            CommandGroup(after: .toolbar) {
                Button(showWordCountWidget ? "Hide Word Count Widget" : "Show Word Count Widget") {
                    showWordCountWidget.toggle()
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .toggleWordCountWidget))

                Button(showCharacterCountWidget ? "Hide Character Count Widget" : "Show Character Count Widget") {
                    showCharacterCountWidget.toggle()
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .toggleCharacterCountWidget))
            }

            // App Menu Bar: Help Section
            // macOS renders its native Help Search box at the very top automatically;
            // Search Help is fixed as the top custom item, followed by the 8 Help items sorted alphabetically.
            // ("About LemmaGauge" lives in the App Name menu while remaining searchable in HelpCatalog.)
            CommandGroup(replacing: .help) {
                Button("Search Help") {
                    openHelpSearch()
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .searchHelp))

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
                    .optionalKeyboardShortcut(shortcutStore.binding(for: .clearSearchFilter))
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
                    Button("Privacy Policy") {
                        if let url = URL(string: "https://www.crispvanelabs.com/lemmagauge-privacy") {
                            openURL(url)
                        }
                    }
                }

                // 6. Report a Concern
                Menu(HelpMenuItem.reportAConcern.title) {
                    Button("Report a Bug or UX Issue") {
                        if let url = URL(string: "https://github.com/crispvane-labs/lemmagauge/issues") {
                            openURL(url)
                        }
                    }
                    Button("Report a Security Vulnerability") {
                        if let url = URL(string: "https://github.com/crispvane-labs/lemmagauge/security") {
                            openURL(url)
                        }
                    }
                    Divider()
                    Button("Copy Diagnostic Summary (Zero-PII)") {
                        copyZeroPIIDiagnostics()
                    }
                    .optionalKeyboardShortcut(shortcutStore.binding(for: .copyDiagnosticSummary))
                }

                // 6. Search Operator & Command Reference
                Button(HelpMenuItem.searchOperatorAndCommandReference.title) {
                    openHelpTopic("search-operator-reference")
                }

                // 7. Shortcut Keys (alphabetical guide to all app shortcuts)
                Button(HelpMenuItem.shortcutKeys.title) {
                    openHelpTopic("shortcut-keys-guide")
                }
                .optionalKeyboardShortcut(shortcutStore.binding(for: .shortcutKeysGuide))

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
            HelpViewerWindow(helpState: helpState, shortcutStore: shortcutStore)
                .preferredColorScheme(preferredColorScheme)
        }
        .defaultSize(width: 720, height: 500)

        // Menu Bar Widget 1: Dynamic Live Word Count
        MenuBarExtra(isInserted: $showWordCountWidget) {
            MenuBarWidgetPopover(
                viewModel: viewModel,
                shortcutStore: shortcutStore,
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
                shortcutStore: shortcutStore,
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

        // App Settings Scene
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
                storedAIConsentVersion: $storedAIConsentVersion,
                storedAIConsentTimestamp: $storedAIConsentTimestamp,
                storedAppearanceModeRaw: $storedAppearanceModeRaw,
                captureCoordinator: captureCoordinator,
                geminiSettings: geminiSettings,
                shortcutStore: shortcutStore
            )
            .preferredColorScheme(preferredColorScheme)
        }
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
        pasteboard.setData(Data(), forType: SelectionCaptureCoordinator.ownCopyPasteboardType)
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
        pasteboard.setData(Data(), forType: SelectionCaptureCoordinator.ownCopyPasteboardType)
    }
}
#endif
