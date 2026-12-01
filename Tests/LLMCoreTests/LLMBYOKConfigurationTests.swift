import Foundation
import Testing
@testable import LLMCore

@Suite("Configuration-driven BYOK")
struct LLMBYOKConfigurationTests {
    @Test("OpenRouter auxiliary defaults use DeepSeek V4.1 Flash 1017 without replacing explicit choices")
    func openRouterAuxiliaryDefault() throws {
        let configuration = LLMBYOKConfiguration.openRouter
        #expect(configuration.options.auxiliaryModel == "deepseek/deepseek-v4.1-flash-1017")
        #expect(SupportedModel(rawValue: try #require(configuration.options.auxiliaryModel)) == .deepSeekV4_1Flash1017)
        try configuration.validate()

        var custom = configuration
        custom.options.auxiliaryModel = "vendor/custom-title-model"
        let restored = try JSONDecoder().decode(LLMBYOKConfiguration.self, from: JSONEncoder().encode(custom))
        #expect(restored.options.auxiliaryModel == "vendor/custom-title-model")

        // Persisted connections are explicit user configuration, not preset defaults to rewrite.
        for modelID in ["openai/gpt-3.5-turbo", "deepseek/deepseek-chat"] {
            custom.options.auxiliaryModel = modelID
            let legacy = try JSONDecoder().decode(LLMBYOKConfiguration.self, from: JSONEncoder().encode(custom))
            #expect(legacy.options.auxiliaryModel == modelID)
        }
    }

    @Test("Presets are ordinary, key-free configurations", arguments: LLMBYOKPreset.allCases)
    func presetRoundTrip(preset: LLMBYOKPreset) throws {
        let configuration = preset.configuration
        try configuration.validate()
        let data = try JSONEncoder().encode(configuration)
        let restored = try JSONDecoder().decode(LLMBYOKConfiguration.self, from: data)
        #expect(restored == configuration)
        #expect(restored.preset == preset)
        #expect(!preset.displayName.isEmpty)
        #expect(restored.chatCompletionsURL.path.hasSuffix("/chat/completions"))
        #expect(!String(decoding: data, as: UTF8.self).contains("apiKey"))
    }

    @Test("Additional presets use official API roots, not aggregator/model-name routing", arguments: [
        (LLMBYOKPreset.deepSeek, "https://api.deepseek.com/"),
        (.xAI, "https://api.x.ai/v1/"), (.mistral, "https://api.mistral.ai/v1/"),
        (.groq, "https://api.groq.com/openai/v1/"), (.together, "https://api.together.ai/v1/"),
        (.moonshot, "https://api.moonshot.ai/v1/"), (.moonshotChina, "https://api.moonshot.cn/v1/"),
        (.dashScope, "https://dashscope.aliyuncs.com/compatible-mode/v1/"),
        (.dashScopeInternational, "https://dashscope-intl.aliyuncs.com/compatible-mode/v1/"),
        (.miniMax, "https://api.minimax.io/v1/"), (.miniMaxChina, "https://api.minimax.cn/v1/"),
        (.siliconFlow, "https://api.siliconflow.cn/v1/")
    ])
    func additionalPresetEndpoints(preset: LLMBYOKPreset, baseURL: String) throws {
        try preset.configuration.validate()
        #expect(preset.configuration.baseURL.absoluteString == baseURL)
        #expect(preset.configuration.chatCompletionsURL.absoluteString == baseURL + "chat/completions")
        #expect(!preset.configuration.options.openRouterExtensions)
        #expect(!preset.configuration.options.supportsImageGeneration)
    }

    @Test("Regional keys/endpoints and namespaced model IDs are not silently interchanged")
    func additionalPresetBoundaries() throws {
        #expect(LLMBYOKConfiguration.moonshot.baseURL.host != LLMBYOKConfiguration.moonshotChina.baseURL.host)
        #expect(LLMBYOKConfiguration.miniMax.baseURL.host != LLMBYOKConfiguration.miniMaxChina.baseURL.host)
        #expect(LLMBYOKConfiguration.dashScope.baseURL.host != LLMBYOKConfiguration.dashScopeInternational.baseURL.host)
        for configuration in [LLMBYOKConfiguration.groq, .together, .siliconFlow] {
            #expect(try configuration.modelMapping.resolve("provider/model:preview") == "provider/model:preview")
        }
        #expect(!LLMBYOKConfiguration.mistral.options.includeUsage)
        #expect(try LLMBYOKConfiguration.deepSeek.modelMapping.resolve("deepseek/native-model") == "native-model")
        #expect(try LLMBYOKConfiguration.xAI.modelMapping.resolve("x-ai/native-model") == "native-model")
        #expect(try LLMBYOKConfiguration.mistral.modelMapping.resolve("mistralai/native-model") == "native-model")
    }

    @Test("The preset menu exposes only integrated catalogs")
    func integratedPresetCatalog() {
        #expect(Set(LLMBYOKPreset.allCases.map(\.rawValue)) == Set([
            "openrouter", "openai", "anthropic", "gemini", "deepseek", "xai", "mistral",
            "groq", "together", "moonshot", "moonshot-china", "dashscope",
            "dashscope-international", "minimax", "minimax-china", "siliconflow"
        ]))
        for preset in LLMBYOKPreset.allCases {
            #expect(preset.configuration.modelDiscovery == .init(format: preset == .anthropic ? .anthropic : .openAI))
        }
        #expect(LLMBYOKConfiguration.miniMax.modelsURL?.absoluteString == "https://api.minimax.io/v1/models")
        #expect(LLMBYOKConfiguration.miniMaxChina.modelsURL?.absoluteString == "https://api.minimax.cn/v1/models")
    }

    @Test("Custom models don't need a vendor enum")
    func customModelMapping() throws {
        let configuration = LLMBYOKConfiguration(
            baseURL: URL(string: "https://Gateway.Example.com/custom-api/v1")!,
            defaultModel: "logical-model",
            modelMapping: .init(aliases: ["logical-model": "team/model:v2"])
        )
        try configuration.validate()
        #expect(configuration.preset == nil)
        #expect(try configuration.modelMapping.resolve("logical-model") == "team/model:v2")
        #expect(configuration.chatCompletionsURL.host == "gateway.example.com")
        #expect(configuration.chatCompletionsURL.path == "/custom-api/v1/chat/completions")
    }

    @Test("Unsafe URL syntax is rejected before attaching a key", arguments: [
        "http://gateway.example.com/v1", "https://user:secret@gateway.example.com/v1",
        "https://gateway.example.com/v1?api_key=secret", "https://gateway.example.com/v1#secret",
        "https://gateway.example.com/v1/%2e%2e/private", "https://gateway.example.com/v1/../private"
    ])
    func rejectEndpointSyntax(value: String) throws {
        let url = try #require(URL(string: value))
        let configuration = LLMBYOKConfiguration(baseURL: url)
        #expect(throws: LLMBYOKConfigurationValidationError.self) { try configuration.validate() }
    }

    @Test("Unknown versions and oversized configurations fail closed")
    func invalidConfiguration() throws {
        var configuration = LLMBYOKConfiguration.openAI
        configuration.version = 2
        #expect(throws: LLMBYOKConfigurationValidationError.self) { try configuration.validate() }
        configuration = .init(baseURL: URL(string: "https://gateway.example.com/v1")!, modelMapping: .init(aliases: ["m": String(repeating: "a", count: 5000)]))
        #expect(throws: LLMBYOKConfigurationValidationError.self) { try configuration.validate() }
    }

    @Test("A minimal configuration uses protocol defaults")
    func minimalConfiguration() throws {
        let data = Data(#"{"baseURL":"https://gateway.example.com/v1/"}"#.utf8)
        let configuration = try JSONDecoder().decode(LLMBYOKConfiguration.self, from: data)
        try configuration.validate()
        #expect(configuration.apiFormat == .chatCompletions)
        #expect(configuration.options.requiresDoneMarker)
        #expect(configuration.modelMapping.aliases.isEmpty)
    }

    @Test("Partial nested settings inherit protocol defaults")
    func partialOptions() throws {
        let data = Data(#"{"baseURL":"https://gateway.example.com/v1/","modelMapping":{"aliases":{"logical":"actual"}},"options":{"includeUsage":false}}"#.utf8)
        let configuration = try JSONDecoder().decode(LLMBYOKConfiguration.self, from: data)
        try configuration.validate()
        #expect(try configuration.modelMapping.resolve("logical") == "actual")
        #expect(!configuration.options.includeUsage)
        #expect(configuration.options.requiresDoneMarker)
        #expect(configuration.options.tokenLimitParameter == .maxTokens)
    }

    @Test("Presets accept unknown model IDs without a vendor or catalog allowlist", arguments: LLMBYOKPreset.allCases)
    func unrestrictedModelIDs(preset: LLMBYOKPreset) throws {
        for model in ["future-family-v99", "team/future-model:preview", "another-vendor/new-model"] {
            #expect(try preset.configuration.modelMapping.resolve(model) == model)
        }
    }

    @Test("Old serialized model filters no longer restrict BYOK")
    func legacyModelFilters() throws {
        let data = Data(#"{"baseURL":"https://gateway.example.com/v1/","modelMapping":{"allowedPrefixes":["old-"],"deniedSubstrings":["future"]}}"#.utf8)
        let configuration = try JSONDecoder().decode(LLMBYOKConfiguration.self, from: data)
        #expect(try configuration.modelMapping.resolve("future-model") == "future-model")
        let encoded = String(decoding: try JSONEncoder().encode(configuration), as: UTF8.self)
        #expect(!encoded.contains("allowedPrefixes"))
        #expect(!encoded.contains("deniedSubstrings"))
    }

    @Test("Only malformed or oversized model IDs are rejected", arguments: ["", " ", "model\nname", "model\u{0}", String(repeating: "m", count: 513)])
    func malformedModelIDs(model: String) {
        #expect(throws: LLMBYOKConfigurationValidationError.self) { try LLMBYOKConfiguration.ModelMapping().resolve(model) }
    }

    @Test("Discovery has protocol defaults and preset-specific native authentication")
    func modelDiscoveryDefaults() throws {
        let old = try JSONDecoder().decode(LLMBYOKConfiguration.self, from: Data(#"{"baseURL":"https://gateway.example.com/v1/"}"#.utf8))
        #expect(old.modelDiscovery == .init())
        #expect(old.modelsURL?.absoluteString == "https://gateway.example.com/v1/models")
        #expect(LLMBYOKConfiguration.anthropic.modelDiscovery?.format == .anthropic)
        #expect(LLMBYOKConfiguration.gemini.modelsURL?.path == "/v1beta/openai/models")
        let custom = LLMBYOKConfiguration(baseURL: URL(string: "https://gateway.example.com/custom/v1/")!, modelDiscovery: .init(path: "catalog/models"))
        try custom.validate()
        #expect(custom.modelsURL?.path == "/custom/v1/catalog/models")
    }

    @Test("Explicitly disabling discovery survives serialization and does not restrict models")
    func disabledModelDiscovery() throws {
        let configuration = LLMBYOKConfiguration(baseURL: URL(string: "https://gateway.example.com/v1/")!, modelDiscovery: nil)
        let restored = try JSONDecoder().decode(LLMBYOKConfiguration.self, from: JSONEncoder().encode(configuration))
        try restored.validate()
        #expect(restored.modelDiscovery == nil)
        #expect(restored.modelsURL == nil)
        #expect(try restored.modelMapping.resolve("future/model") == "future/model")
        let model = LLMBYOKModel(id: "future/model", name: "Future model")
        #expect(model.model == .other("future/model"))
        #expect(model.displayName == "Future model")
        #expect(LLMBYOKModel(id: "unknown").displayName == "unknown")
    }

    @Test("Discovery paths cannot change origin or escape the configured API root", arguments: [
        "", "/models", "../models", "models/../secret", "https://evil.example/models", "//evil.example/models",
        "models?key=secret", "models#secret", "models/%2e%2e/secret", "models//user"
    ])
    func unsafeDiscoveryPath(path: String) {
        let configuration = LLMBYOKConfiguration(baseURL: URL(string: "https://gateway.example.com/v1/")!, modelDiscovery: .init(path: path))
        #expect(throws: LLMBYOKConfigurationValidationError.self) { try configuration.validate() }
    }
}
