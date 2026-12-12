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
    ]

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
        if let bundleID = bundleIdentifier?.lowercased(), excludedBundleIDs.contains(bundleID) {
            return "Excluded sensitive app — live capture paused"
        }
        return nil
    }

    public func shouldBlockCapture(
        bundleIdentifier: String?,
        isSecureInputEnabled: Bool,
        accessibilityRole: String? = nil,
        hasConcealedPasteboardType: Bool = false
    ) -> Bool {
        blockReason(
            bundleIdentifier: bundleIdentifier,
            isSecureInputEnabled: isSecureInputEnabled,
            accessibilityRole: accessibilityRole,
            hasConcealedPasteboardType: hasConcealedPasteboardType
        ) != nil
    }
}
