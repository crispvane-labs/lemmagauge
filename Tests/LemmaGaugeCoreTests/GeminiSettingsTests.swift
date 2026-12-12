import Testing
@testable import LemmaGaugeCore

@Suite("Gemini BYOK Settings, Keychain Validation & 5.1.2(i) Consent Tests")
struct GeminiSettingsTests {
    @Test("Key validator rejects empty, whitespace, short, and placeholder API keys")
    func keyValidationRejectsInvalidInputs() {
        #expect(GeminiKeyValidator.validate("") == .failure(.empty))
        #expect(GeminiKeyValidator.validate("   \n ") == .failure(.empty))
        #expect(GeminiKeyValidator.validate("AIzaSy invalid key with spaces") == .failure(.containsWhitespace))
        #expect(GeminiKeyValidator.validate("short_key_123") == .failure(.tooShort))
        #expect(GeminiKeyValidator.validate("YOUR_API_KEY_HERE_1234567890") == .failure(.placeholderValue))
    }

    @Test("Key validator trims valid keys and produces masked preview without exposing full secret")
    func keyValidationAndMasking() {
        let validKey = "  AIzaSyTestFakeKeyValue1234567890ABCD  "
        let result = GeminiKeyValidator.validate(validKey)
        #expect(result == .success("AIzaSyTestFakeKeyValue1234567890ABCD"))
        #expect(GeminiKeyValidator.maskedPreview(for: "AIzaSyTestFakeKeyValue1234567890ABCD") == "AIza••••ABCD")
    }

    @Test("AI analysis remains disabled until BOTH a valid key is stored AND explicit 5.1.2(i) consent is granted")
    @MainActor
    func dualGateKeyAndConsent() {
        let store = InMemorySecretStore()
        let controller = GeminiSettingsController(secretStore: store)

        // Initially offline-only
        #expect(!controller.hasStoredAPIKey)
        #expect(!controller.isAIAnalysisEnabled)
        #expect(controller.readinessSummary == "Offline Only")
        #expect(controller.loadAuthorizedAPIKey() == nil)

        // Saving key alone does NOT enable AI without explicit opt-in consent
        let saved = controller.saveAPIKey("AIzaSyTestFakeKeyValue1234567890ABCD")
        #expect(saved)
        #expect(controller.hasStoredAPIKey)
        #expect(controller.maskedKeyPreview == "AIza••••ABCD")
        #expect(!controller.isAIAnalysisEnabled)
        #expect(controller.readinessSummary == "Consent Required")
        #expect(controller.loadAuthorizedAPIKey() == nil)

        // Granting explicit 5.1.2(i) consent unlocks authorized key loading
        controller.grantConsent()
        #expect(controller.isAIAnalysisEnabled)
        #expect(controller.readinessSummary == "Ready (gemini-3.5-flash-lite)")
        #expect(controller.loadAuthorizedAPIKey() == "AIzaSyTestFakeKeyValue1234567890ABCD")

        // Revoking consent immediately disables AI even while key stays in Keychain
        controller.revokeConsent()
        #expect(!controller.isAIAnalysisEnabled)
        #expect(controller.readinessSummary == "Consent Required")
        #expect(controller.loadAuthorizedAPIKey() == nil)

        // Deleting key clears stored secret and preview
        controller.deleteAPIKey()
        #expect(!controller.hasStoredAPIKey)
        #expect(controller.maskedKeyPreview == nil)
        #expect(controller.readinessSummary == "Offline Only")
    }

    @Test("Custom model ID resolves cleanly and falls back to default free model when blank")
    @MainActor
    func customModelResolution() {
        let controller = GeminiSettingsController(
            secretStore: InMemorySecretStore(),
            selectedModel: .custom,
            customModelID: "   "
        )
        #expect(controller.resolvedModelID == "gemini-3.5-flash-lite")

        controller.customModelID = "  gemini-4-hydrogen  "
        #expect(controller.resolvedModelID == "gemini-4-hydrogen")
    }
}
