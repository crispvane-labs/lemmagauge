import Foundation

/// Identifies how the currently analyzed text entered LemmaGauge.
public enum CaptureChannel: String, Codable, Sendable, Equatable {
    case manual = "Manual"
    case liveHighlight = "Live Highlight"
    case clipboard = "Clipboard"
    case macOSService = "macOS Service"
}

/// Security guard preventing LemmaGauge from capturing text from password managers,
/// secure input fields, or terminals (Microsoft SDL threat mitigation).
public struct SensitiveAppFilter: Sendable, Equatable {
    public static let defaultExcludedBundleIDs: Set<String> = [
        "com.apple.passwords",
        "com.apple.keychainaccess",
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "com.dashlane.dashlane",
        "org.keepassxc.keepassxc",
        "com.apple.terminal",
        "com.googlecode.iterm2",
        "com.lastpass.lastpass",
        "in.sinew.enpass-desktop",
        "me.proton.pass.electron",
        "dev.warp.warp-stable",
        "com.mitchellh.ghostty",
        "net.kovidgoyal.kitty",
        "org.alacritty",
        "com.github.wez.wezterm",
        "co.zeit.hyper",
    ]

    /// Vendor bundle-ID families (lower-cased prefixes). Password managers ship helper, launcher, beta, and
    /// App Store variants under the same prefix; matching the family keeps a renamed variant from slipping through.
    public static let defaultExcludedBundleIDPrefixes: [String] = [
        "com.1password.",
        "com.agilebits.",
        "com.bitwarden.",
        "com.dashlane.",
        "com.lastpass.",
        "com.nordpass.",
        "com.keepersecurity.",
        "com.callpod.keepermac",
        "me.proton.pass",
        "org.keepassxc.",
    ]

    /// Secure text fields report role `AXTextField` with **subrole** `AXSecureTextField`, so both the
    /// role and the subrole of the focused element are compared against this set.
    public static let secureAccessibilityRoles: Set<String> = [
        "AXSecureTextField",
        "AXPasswordField",
    ]

    public let excludedBundleIDs: Set<String>

    public init(additionalExcludedBundleIDs: Set<String> = []) {
        let normalizedExtra = Set(additionalExcludedBundleIDs.map { $0.lowercased() })
        self.excludedBundleIDs = Self.defaultExcludedBundleIDs.union(normalizedExtra)
    }

    /// Returns a human-readable block reason if capture must be refused, or `nil` if safe to capture.
    public func blockReason(
        bundleIdentifier: String?,
        isSecureInputEnabled: Bool,
        accessibilityRole: String? = nil,
        accessibilitySubrole: String? = nil,
        hasConcealedPasteboardType: Bool = false
    ) -> String? {
        if isSecureInputEnabled {
            return "Protected input active — live capture paused"
        }
        if hasConcealedPasteboardType {
            return "Concealed clipboard item ignored"
        }
        if let role = accessibilityRole, Self.secureAccessibilityRoles.contains(role) {
            return "Password field — live capture paused"
        }
        if let subrole = accessibilitySubrole, Self.secureAccessibilityRoles.contains(subrole) {
            return "Password field — live capture paused"
        }
        if let bundleID = bundleIdentifier?.lowercased() {
            if excludedBundleIDs.contains(bundleID)
                || Self.defaultExcludedBundleIDPrefixes.contains(where: { bundleID.hasPrefix($0) }) {
                return "Excluded sensitive app — live capture paused"
            }
        }
        return nil
    }

    public func shouldBlockCapture(
        bundleIdentifier: String?,
        isSecureInputEnabled: Bool,
        accessibilityRole: String? = nil,
        accessibilitySubrole: String? = nil,
        hasConcealedPasteboardType: Bool = false
    ) -> Bool {
        blockReason(
            bundleIdentifier: bundleIdentifier,
            isSecureInputEnabled: isSecureInputEnabled,
            accessibilityRole: accessibilityRole,
            accessibilitySubrole: accessibilitySubrole,
            hasConcealedPasteboardType: hasConcealedPasteboardType
        ) != nil
    }
}
