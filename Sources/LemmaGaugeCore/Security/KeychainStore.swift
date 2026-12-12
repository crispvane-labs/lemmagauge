import Foundation
import Security

/// Validation errors for user-entered Gemini API keys.
public enum GeminiKeyValidationError: Error, LocalizedError, Sendable, Equatable {
    case empty
    case containsWhitespace
    case tooShort
    case placeholderValue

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
        }
    }
}

/// Validates and masks user-entered Gemini API keys without logging the raw secret.
public enum GeminiKeyValidator {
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
        guard trimmed.count >= 20 else {
            return .failure(.tooShort)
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
public struct KeychainSecretStore: SecretKeyStore, Sendable {
    public let service: String
    public let account: String

    public init(
        service: String = "com.crispvanelabs.lemmagauge",
        account: String = "gemini-api-key"
    ) {
        self.service = service
        self.account = account
    }

    public func saveKey(_ key: String) throws {
        guard let data = key.data(using: .utf8) else {
            throw SecretStoreError.encodingFailure
        }

        // Delete any existing entry first for atomic clean replacement.
        try? deleteKey()

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: data,
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw SecretStoreError.keychainFailure(status: status)
        }
    }

    public func loadKey() throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw SecretStoreError.keychainFailure(status: status)
        }
        guard let data = item as? Data, let key = String(data: data, encoding: .utf8) else {
            return nil
        }
        return key
    }

    public func deleteKey() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw SecretStoreError.keychainFailure(status: status)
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
