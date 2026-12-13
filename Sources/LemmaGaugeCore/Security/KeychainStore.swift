import Foundation
import Security

/// Validation errors for user-entered Gemini API keys.
public enum GeminiKeyValidationError: Error, LocalizedError, Sendable, Equatable {
    case empty
    case containsWhitespace
    case tooShort
    case placeholderValue
    case tooLong
    case invalidCharacters

    public var errorDescription: String? {
        switch self {
        case .empty:
            return "API key cannot be empty."
        case .containsWhitespace:
            return "API key must not contain spaces or line breaks."
        case .tooShort:
            return "API key looks too short. Paste the full key from Google AI Studio."
        case .placeholderValue:
            return "Replace the placeholder text with your real Gemini API key."
        case .tooLong:
            return "API key is too long. Paste only the key from Google AI Studio."
        case .invalidCharacters:
            return "API key contains characters that cannot be part of a Gemini API key."
        }
    }
}

/// Validates and masks user-entered Gemini API keys without logging the raw secret.
public enum GeminiKeyValidator {
    public static let maxKeyLength = 256

    public static func validate(_ rawKey: String) -> Result<String, GeminiKeyValidationError> {
        let trimmed = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failure(.empty)
        }
        if trimmed.contains(where: { $0.isWhitespace || $0.isNewline }) {
            return .failure(.containsWhitespace)
        }
        let lower = trimmed.lowercased()
        if lower.contains("your_api_key") || lower.contains("paste_key") || lower == "example" {
            return .failure(.placeholderValue)
        }
        // The key travels in an HTTP header: only printable ASCII is ever valid there. Rejecting control
        // characters, zero-width characters, and look-alike Unicode also blocks header smuggling attempts.
        guard trimmed.unicodeScalars.allSatisfy({ (0x21...0x7E).contains($0.value) }) else {
            return .failure(.invalidCharacters)
        }
        guard trimmed.count >= 20 else {
            return .failure(.tooShort)
        }
        guard trimmed.count <= maxKeyLength else {
            return .failure(.tooLong)
        }
        return .success(trimmed)
    }

    public static func maskedPreview(for key: String) -> String {
        guard key.count >= 10 else {
            return "••••••••"
        }
        let prefix = key.prefix(4)
        let suffix = key.suffix(4)
        return "\(prefix)••••\(suffix)"
    }
}

/// Storage errors for Keychain operations.
public enum SecretStoreError: Error, LocalizedError, Sendable, Equatable {
    case keychainFailure(status: Int32)
    case encodingFailure

    public var errorDescription: String? {
        switch self {
        case .keychainFailure(let status):
            return "macOS Keychain operation failed (status \(status))."
        case .encodingFailure:
            return "Unable to encode API key for secure storage."
        }
    }
}

/// Abstract secret storage protocol allowing Keychain in production and in-memory storage in unit tests.
public protocol SecretKeyStore: Sendable {
    func saveKey(_ key: String) throws
    func loadKey() throws -> String?
    func deleteKey() throws
}

/// Production macOS Keychain secret store (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`).
///
/// `kSecAttrAccessible` is only honoured by the **data protection keychain**. On macOS the legacy
/// file-based login keychain silently ignores it, so this store always tries the data protection keychain
/// first (`kSecUseDataProtectionKeychain`). That keychain needs an application-identifier / keychain-access-group
/// entitlement, which signed App Store and provisioned Developer ID builds have. Builds without it
/// (ad-hoc or unsigned developer builds) receive `errSecMissingEntitlement` and fall back to the login
/// keychain, where the item is still protected by the login keychain's per-application access control.
///
/// The Keychain service name is derived from the running build's bundle identifier. It used to be one fixed
/// string, so every build on the Mac (App Store, Direct, a developer or test build) addressed the same item
/// and a test build could read, overwrite, or delete the key saved by the installed app.
public struct KeychainSecretStore: SecretKeyStore, Sendable {
    /// The fixed service name every build shared up to and including v0.1.0-rc2.
    public static let legacySharedService = "com.crispvanelabs.lemmagauge"
    /// The Direct release build. It is the only build that adopts a key from `legacySharedService`.
    public static let directReleaseBundleIdentifier = "com.crispvanelabs.lemmagauge.direct"

    public let service: String
    public let account: String
    /// A service whose item is moved into `service` the first time no item is found there.
    public let legacyServiceToMigrate: String?

    /// Service name for a build: its own bundle identifier, so builds never share an item. A process
    /// without a bundle identifier (command-line tools, test runners) gets a name no app build uses.
    public static func defaultService(bundleIdentifier: String?) -> String {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty else {
            return legacySharedService + ".unbundled"
        }
        return bundleIdentifier
    }

    /// Only the Direct release build migrates the key that rc2 and earlier stored under the shared name.
    /// The App Store build's identifier equals the shared name, so it needs no migration, and every other
    /// build (developer, test, renamed) deliberately starts empty.
    public static func defaultLegacyService(bundleIdentifier: String?) -> String? {
        bundleIdentifier == directReleaseBundleIdentifier ? legacySharedService : nil
    }

    public init(
        bundleIdentifier: String? = Bundle.main.bundleIdentifier,
        account: String = "gemini-api-key"
    ) {
        self.init(
            service: Self.defaultService(bundleIdentifier: bundleIdentifier),
            account: account,
            legacyServiceToMigrate: Self.defaultLegacyService(bundleIdentifier: bundleIdentifier)
        )
    }

    public init(service: String, account: String = "gemini-api-key", legacyServiceToMigrate: String? = nil) {
        self.service = service
        self.account = account
        self.legacyServiceToMigrate = legacyServiceToMigrate == service ? nil : legacyServiceToMigrate
    }

    private func baseQuery(dataProtection: Bool, service: String? = nil) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service ?? self.service,
            kSecAttrAccount as String: account,
        ]
        if dataProtection {
            query[kSecUseDataProtectionKeychain as String] = true
        }
        return query
    }

    /// Statuses that mean "this build cannot use the data protection keychain at all".
    private static func isDataProtectionUnavailable(_ status: OSStatus) -> Bool {
        status == errSecMissingEntitlement || status == errSecNotAvailable
    }

    public func saveKey(_ key: String) throws {
        guard let data = key.data(using: .utf8), !data.isEmpty else {
            throw SecretStoreError.encodingFailure
        }

        let status = upsert(data, dataProtection: true)
        if status == errSecSuccess {
            // Remove any copy an older build left in the legacy login keychain.
            _ = SecItemDelete(baseQuery(dataProtection: false) as CFDictionary)
            return
        }
        guard Self.isDataProtectionUnavailable(status) else {
            throw SecretStoreError.keychainFailure(status: status)
        }

        let legacyStatus = upsert(data, dataProtection: false)
        guard legacyStatus == errSecSuccess else {
            throw SecretStoreError.keychainFailure(status: legacyStatus)
        }
    }

    /// Updates the existing item in place and only adds when none exists, so a failed write can never
    /// destroy the previously stored key (the old delete-then-add sequence could).
    private func upsert(_ data: Data, dataProtection: Bool) -> OSStatus {
        let query = baseQuery(dataProtection: dataProtection)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        guard updateStatus == errSecItemNotFound else {
            return updateStatus
        }

        var addQuery = query
        addQuery.merge(attributes) { _, new in new }
        addQuery[kSecAttrSynchronizable as String] = false
        return SecItemAdd(addQuery as CFDictionary, nil)
    }

    public func loadKey() throws -> String? {
        if let key = try loadKey(fromService: service) {
            return key
        }
        guard let legacyServiceToMigrate, let legacyKey = try loadKey(fromService: legacyServiceToMigrate) else {
            return nil
        }
        // Move, never copy: the shared item is removed only after the key is safely stored under this
        // build's own service, so a failed save leaves the original in place.
        try saveKey(legacyKey)
        deleteAll(service: legacyServiceToMigrate)
        return legacyKey
    }

    @discardableResult
    private func deleteAll(service: String) -> OSStatus? {
        var firstFailure: OSStatus?
        for dataProtection in [true, false] {
            let status = SecItemDelete(baseQuery(dataProtection: dataProtection, service: service) as CFDictionary)
            let tolerated = status == errSecSuccess
                || status == errSecItemNotFound
                || (dataProtection && Self.isDataProtectionUnavailable(status))
            if !tolerated, firstFailure == nil {
                firstFailure = status
            }
        }
        return firstFailure
    }

    private func loadKey(fromService service: String) throws -> String? {
        var lastFailure: OSStatus?
        for dataProtection in [true, false] {
            var query = baseQuery(dataProtection: dataProtection, service: service)
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne

            var item: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &item)
            if status == errSecSuccess {
                guard let data = item as? Data, let key = String(data: data, encoding: .utf8) else {
                    continue
                }
                return key
            }
            if status == errSecItemNotFound || (dataProtection && Self.isDataProtectionUnavailable(status)) {
                continue
            }
            lastFailure = status
        }
        if let lastFailure {
            throw SecretStoreError.keychainFailure(status: lastFailure)
        }
        return nil
    }

    public func deleteKey() throws {
        let failure = deleteAll(service: service)
        // "Delete" must not leave a not-yet-migrated copy behind for the next launch to adopt.
        if let legacyServiceToMigrate {
            deleteAll(service: legacyServiceToMigrate)
        }
        if let failure {
            throw SecretStoreError.keychainFailure(status: failure)
        }
    }
}

/// Thread-safe in-memory secret store for deterministic unit testing without touching login Keychain.
public final class InMemorySecretStore: SecretKeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var storedKey: String?

    public init(initialKey: String? = nil) {
        self.storedKey = initialKey
    }

    public func saveKey(_ key: String) throws {
        lock.lock()
        defer { lock.unlock() }
        storedKey = key
    }

    public func loadKey() throws -> String? {
        lock.lock()
        defer { lock.unlock() }
        return storedKey
    }

    public func deleteKey() throws {
        lock.lock()
        defer { lock.unlock() }
        storedKey = nil
    }
}
