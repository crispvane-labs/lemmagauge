import Testing
@testable import LemmaGaugeCore

@Suite("SensitiveAppFilter & Live Capture Security Tests")
struct SensitiveAppFilterTests {
    let filter = SensitiveAppFilter()

    @Test("Secure Input active immediately blocks capture regardless of app")
    func blocksSecureInput() {
        let reason = filter.blockReason(
            bundleIdentifier: "com.apple.Notes",
            isSecureInputEnabled: true
        )
        #expect(reason != nil)
        #expect(filter.shouldBlockCapture(bundleIdentifier: "com.apple.Notes", isSecureInputEnabled: true))
    }

    @Test("AXSecureTextField role blocks capture even in normal browser or writing app")
    func blocksSecureFieldRole() {
        let reason = filter.blockReason(
            bundleIdentifier: "com.apple.Safari",
            isSecureInputEnabled: false,
            accessibilityRole: "AXSecureTextField"
        )
        #expect(reason == "Password field — live capture paused")
    }

    @Test("Concealed pasteboard marker from password managers is blocked")
    func blocksConcealedPasteboard() {
        let reason = filter.blockReason(
            bundleIdentifier: "com.apple.Notes",
            isSecureInputEnabled: false,
            hasConcealedPasteboardType: true
        )
        #expect(reason == "Concealed clipboard item ignored")
    }

    @Test("Default excluded password managers and terminals are blocked case-insensitively")
    func blocksDefaultExcludedApps() {
        #expect(filter.shouldBlockCapture(bundleIdentifier: "com.apple.Passwords", isSecureInputEnabled: false))
        #expect(filter.shouldBlockCapture(bundleIdentifier: "com.apple.keychainaccess", isSecureInputEnabled: false))
        #expect(filter.shouldBlockCapture(bundleIdentifier: "com.1password.1password", isSecureInputEnabled: false))
        #expect(filter.shouldBlockCapture(bundleIdentifier: "com.bitwarden.desktop", isSecureInputEnabled: false))
        #expect(filter.shouldBlockCapture(bundleIdentifier: "com.apple.Terminal", isSecureInputEnabled: false))
    }

    @Test("Custom user-excluded bundle IDs are blocked while normal writing apps are allowed")
    func customExcludedAndAllowedApps() {
        let customFilter = SensitiveAppFilter(additionalExcludedBundleIDs: ["com.example.SecretVault"])
        #expect(customFilter.shouldBlockCapture(bundleIdentifier: "com.example.secretvault", isSecureInputEnabled: false))
        #expect(!customFilter.shouldBlockCapture(bundleIdentifier: "com.apple.Notes", isSecureInputEnabled: false))
        #expect(!customFilter.shouldBlockCapture(bundleIdentifier: "com.apple.iWork.Pages", isSecureInputEnabled: false))
        #expect(!customFilter.shouldBlockCapture(bundleIdentifier: "com.apple.Safari", isSecureInputEnabled: false))
    }

    @Test("ViewModel ignores captures while paused and preserves existing text when a sensitive field blocks capture")
    @MainActor
    func viewModelCaptureAndPauseBehavior() {
        let vm = LemmaGaugeViewModel(initialText: "Initial note.")

        // Blocked capture preserves existing text and surfaces status message
        vm.applyCapturedText(nil, channel: .liveHighlight, blockedReason: "Password field — live capture paused")
        #expect(vm.sourceText == "Initial note.")
        #expect(vm.captureStatusMessage == "Password field — live capture paused")

        // Normal capture clears status message and updates widgets
        vm.applyCapturedText("Two words", channel: .liveHighlight, blockedReason: nil)
        #expect(vm.wordWidgetLabel == "2 W")
        #expect(vm.characterWidgetLabel == "9 C")
        #expect(vm.activeCaptureChannel == .liveHighlight)
        #expect(vm.captureStatusMessage == nil)

        // Paused state ignores incoming captures
        vm.isLiveCapturePaused = true
        vm.applyCapturedText("Should be ignored while paused", channel: .clipboard, blockedReason: nil)
        #expect(vm.sourceText == "Two words")
    }
}
