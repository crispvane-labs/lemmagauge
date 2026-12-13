import Foundation
import Observation

/// Free-tier Gemini models selectable by the user in App Settings.
public enum GeminiFreeModel: String, Codable, Sendable, CaseIterable, Identifiable, Equatable {
    case gemini35FlashLite = "gemini-3.5-flash-lite"
    case gemini4Hydrogen = "gemini-4-hydrogen"
    case gemini38Flash = "gemini-3.8-flash"
    case custom = "custom"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gemini35FlashLite:
            return "Gemini 3.5 Flash-Lite (Fastest Free Tier)"
        case .gemini4Hydrogen:
            return "Gemini 4 Hydrogen (Balanced Free Tier)"
        case .gemini38Flash:
            return "Gemini 3.8 Flash (High-Quality Free Tier)"
        case .custom:
            return "Custom Free Model ID"
        }
    }
}

/// Strict allow-list for Gemini model identifiers. The identifier is interpolated into the request URL path,
/// so anything that could add a path segment, query, or fragment is rejected outright.
public enum GeminiModelIDValidator {
    public static let maxLength = 64

    public static func isValid(_ modelID: String) -> Bool {
        let scalars = modelID.unicodeScalars
        guard !scalars.isEmpty, scalars.count <= maxLength else { return false }
        guard let first = scalars.first, isASCIIAlphanumeric(first) else { return false }
        guard !modelID.contains("..") else { return false }
        return scalars.allSatisfy { isASCIIAlphanumeric($0) || $0 == "-" || $0 == "." || $0 == "_" }
    }

    private static func isASCIIAlphanumeric(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x30...0x39, 0x41...0x5A, 0x61...0x7A:
            return true
        default:
            return false
        }
    }
}

/// Explicit third-party AI data-sharing consent record (Apple App Review Guideline 5.1.2(i)).
public struct AIConsentState: Codable, Sendable, Equatable {
    public static let currentDisclosureVersion = "2026-12-13-v1"

    public var hasAcceptedThirdPartyAIConsent: Bool
    public var consentTimestamp: Date?
    public var consentVersion: String

    public init(
        hasAcceptedThirdPartyAIConsent: Bool = false,
        consentTimestamp: Date? = nil,
        consentVersion: String = Self.currentDisclosureVersion
    ) {
        self.hasAcceptedThirdPartyAIConsent = hasAcceptedThirdPartyAIConsent
        self.consentTimestamp = consentTimestamp
        self.consentVersion = consentVersion
    }

    /// Consent only counts for the disclosure text the user actually saw. When `currentDisclosureVersion`
    /// changes, previously stored consent stops authorizing uploads until the user opts in again.
    public var isValidForCurrentDisclosure: Bool {
        hasAcceptedThirdPartyAIConsent && consentVersion == Self.currentDisclosureVersion
    }

    /// Rebuilds the consent record from persisted preferences without inventing a new timestamp and without
    /// silently upgrading consent that was given for an older disclosure version.
    public static func restored(
        accepted: Bool,
        version: String?,
        timestamp: Date?
    ) -> AIConsentState {
        guard accepted, let version, version == currentDisclosureVersion else {
            return AIConsentState(hasAcceptedThirdPartyAIConsent: false, consentTimestamp: nil)
        }
        return AIConsentState(
            hasAcceptedThirdPartyAIConsent: true,
            consentTimestamp: timestamp,
            consentVersion: version
        )
    }

    /// Official third-party terms linked from the consent sheet.
    public static let thirdPartyTermsURLString = "https://ai.google.dev/gemini-api/terms"

    public static let disclosureBullets: [String] = [
        "Highlighted text is sent directly from your Mac to Google's Gemini API using your own API key. LemmaGauge Contributors never see, receive, or store your text or API key.",
        "Google's unpaid Gemini free tier may log prompts under Google's API terms. Do not highlight passwords, financial records, medical records, or confidential personal data while live AI analysis is active.",
        "Core Word Count, Character Count, Punctuation/Graphemes, and The Nine Parts of Speech always operate 100% offline on-device even when Gemini AI analysis is disabled.",
        "You can pause live sync, revoke AI consent, or delete your Keychain API key at any time in App Settings.",
    ]
}

/// Manages BYOK Gemini API key storage, model selection, and Apple Guideline 5.1.2(i) opt-in consent.
@MainActor
@Observable
public final class GeminiSettingsController {
    public private(set) var hasStoredAPIKey: Bool = false
    public private(set) var maskedKeyPreview: String?
    public var selectedModel: GeminiFreeModel
    public var customModelID: String
    public var consentState: AIConsentState
    public private(set) var statusFeedback: String?
    public private(set) var isErrorFeedback: Bool = false

    private let secretStore: any SecretKeyStore

    public init(
        secretStore: any SecretKeyStore = KeychainSecretStore(),
        selectedModel: GeminiFreeModel = .gemini35FlashLite,
        customModelID: String = "",
        consentState: AIConsentState = AIConsentState()
    ) {
        self.secretStore = secretStore
        self.selectedModel = selectedModel
        self.customModelID = customModelID
        self.consentState = consentState
        refreshStoredKeyState()
    }

    /// Deep AI analysis is ONLY permitted when BOTH a valid Keychain key exists
    /// AND the user has affirmatively granted Guideline 5.1.2(i) consent.
    public var isAIAnalysisEnabled: Bool {
        hasStoredAPIKey && consentState.isValidForCurrentDisclosure
    }

    /// `true` when the custom model field holds something that is not a syntactically valid model ID.
    public var isCustomModelIDInvalid: Bool {
        guard selectedModel == .custom else { return false }
        let trimmed = customModelID.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && !GeminiModelIDValidator.isValid(trimmed)
    }

    public var resolvedModelID: String {
        switch selectedModel {
        case .custom:
            let trimmed = customModelID.trimmingCharacters(in: .whitespacesAndNewlines)
            // Blank or syntactically invalid custom IDs fall back to the default model instead of reaching the URL.
            return GeminiModelIDValidator.isValid(trimmed) ? trimmed : GeminiFreeModel.gemini35FlashLite.rawValue
        default:
            return selectedModel.rawValue
        }
    }

    public var readinessSummary: String {
        if isAIAnalysisEnabled {
            return "Ready (\(resolvedModelID))"
        } else if hasStoredAPIKey && !consentState.isValidForCurrentDisclosure {
            return "Consent Required"
        } else {
            return "Offline Only"
        }
    }

    public func refreshStoredKeyState() {
        do {
            if let existing = try secretStore.loadKey(), !existing.isEmpty {
                hasStoredAPIKey = true
                maskedKeyPreview = GeminiKeyValidator.maskedPreview(for: existing)
            } else {
                hasStoredAPIKey = false
                maskedKeyPreview = nil
            }
        } catch {
            hasStoredAPIKey = false
            maskedKeyPreview = nil
            statusFeedback = error.localizedDescription
            isErrorFeedback = true
        }
    }

    @discardableResult
    public func saveAPIKey(_ rawKey: String) -> Bool {
        switch GeminiKeyValidator.validate(rawKey) {
        case .failure(let validationError):
            statusFeedback = validationError.localizedDescription
            isErrorFeedback = true
            return false
        case .success(let sanitizedKey):
            do {
                try secretStore.saveKey(sanitizedKey)
                hasStoredAPIKey = true
                maskedKeyPreview = GeminiKeyValidator.maskedPreview(for: sanitizedKey)
                statusFeedback = "Saved securely to macOS Keychain."
                isErrorFeedback = false
                return true
            } catch {
                statusFeedback = error.localizedDescription
                isErrorFeedback = true
                return false
            }
        }
    }

    public func deleteAPIKey() {
        do {
            try secretStore.deleteKey()
            hasStoredAPIKey = false
            maskedKeyPreview = nil
            statusFeedback = "API key deleted from macOS Keychain."
            isErrorFeedback = false
        } catch {
            statusFeedback = error.localizedDescription
            isErrorFeedback = true
        }
    }

    public func grantConsent(at date: Date = Date()) {
        consentState = AIConsentState(
            hasAcceptedThirdPartyAIConsent: true,
            consentTimestamp: date,
            consentVersion: AIConsentState.currentDisclosureVersion
        )
        statusFeedback = "Gemini AI opt-in consent recorded."
        isErrorFeedback = false
    }

    public func revokeConsent() {
        consentState = AIConsentState(
            hasAcceptedThirdPartyAIConsent: false,
            consentTimestamp: nil,
            consentVersion: AIConsentState.currentDisclosureVersion
        )
        statusFeedback = "Gemini AI consent revoked. Running offline-only."
        isErrorFeedback = false
    }

    /// Loads the stored API key strictly for an authorized outbound Gemini request.
    public func loadAuthorizedAPIKey() -> String? {
        guard isAIAnalysisEnabled else { return nil }
        return try? secretStore.loadKey()
    }
}
