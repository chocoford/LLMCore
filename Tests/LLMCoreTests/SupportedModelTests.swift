import Foundation
import Testing
@testable import LLMCore

@Suite("Built-in model metadata")
struct SupportedModelTests {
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
