import Foundation
import Testing
@testable import LLMCore

@Suite("Built-in model metadata")
struct SupportedModelTests {
    @Test("DeepSeek V4.1 Flash 1017 uses its snapshot ID without changing the wire format")
    func deepSeekV4_1Flash1017Serialization() throws {
        let model = SupportedModel.deepSeekV4_1Flash1017
        #expect(model.rawValue == "deepseek/deepseek-v4.1-flash-1017")
        #expect(SupportedModel(rawValue: model.rawValue) == model)

        let encoded = try JSONEncoder().encode(model)
        #expect(try JSONDecoder().decode(String.self, from: encoded) == model.rawValue)
        #expect(try JSONDecoder().decode(SupportedModel.self, from: encoded) == model)

        let legacy = try JSONEncoder().encode(SupportedModel.other(model.rawValue))
        #expect(legacy == encoded)
        #expect(try JSONDecoder().decode(SupportedModel.self, from: legacy) == model)
    }

    @Test("DeepSeek V4.1 Flash 1017 participates in model display and capability metadata")
    func deepSeekV4_1Flash1017Metadata() {
        let model = SupportedModel.deepSeekV4_1Flash1017
        #expect(model.displayName == "DeepSeek V4.1 Flash 1017")
        #expect(model.provider == "DeepSeek")
        #expect(model.supportsStreaming)
        #expect(model.supportsImageInput)
        #expect(!model.isImageModel)
        #expect(model.maxContextTokens == 1_048_576)
        #expect(SupportedModel.allChatModels.contains(model))
        #expect(SupportedModel.chatModelsByProvider["DeepSeek"]?.contains(model) == true)
    }

    @Test("DeepSeek V3 is a named model with the existing wire ID")
    func deepSeekV3Serialization() throws {
        let model = SupportedModel.deepSeekV3
        #expect(model.rawValue == "deepseek/deepseek-chat")
        #expect(SupportedModel(rawValue: model.rawValue) == model)

        let encoded = try JSONEncoder().encode(model)
        #expect(try JSONDecoder().decode(String.self, from: encoded) == model.rawValue)
        #expect(try JSONDecoder().decode(SupportedModel.self, from: encoded) == model)

        // Older clients encoded this same ID through .other; the wire format is unchanged.
        let legacy = try JSONEncoder().encode(SupportedModel.other(model.rawValue))
        #expect(legacy == encoded)
        #expect(try JSONDecoder().decode(SupportedModel.self, from: legacy) == model)
    }

    @Test("DeepSeek V3 participates in model display and capability metadata")
    func deepSeekV3Metadata() {
        let model = SupportedModel.deepSeekV3
        #expect(model.displayName == "DeepSeek V3")
        #expect(model.provider == "DeepSeek")
        #expect(model.supportsStreaming)
        #expect(!model.supportsImageInput)
        #expect(!model.isImageModel)
        #expect(model.maxContextTokens == 163_840)
        #expect(SupportedModel.allChatModels.contains(model))
        #expect(SupportedModel.chatModelsByProvider["DeepSeek"]?.contains(model) == true)
    }
}
