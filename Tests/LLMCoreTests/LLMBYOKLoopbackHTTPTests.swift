import Foundation
import Testing
@testable import LLMCore

@Suite("HTTP loopback is an explicit local transport policy")
struct LLMBYOKLoopbackHTTPTests {
    private static let localEndpoints = [
        "http://localhost:11434/v1/", "http://LOCALHOST:11434/v1/",
        "http://127.0.0.1:8080/v1/", "http://[::1]:8080/v1/"
    ]

    @Test("Loopback HTTP requires an explicit opt-in each time", arguments: LLMBYOKLoopbackHTTPTests.localEndpoints)
    func explicitLocalValidation(endpoint: String) throws {
        let configuration = LLMBYOKConfiguration(baseURL: try #require(URL(string: endpoint)))
        #expect(throws: LLMBYOKConfigurationValidationError.self) { try configuration.validate() }
        try configuration.validate(allowHTTPOnLoopback: true)
        let encoded = try JSONEncoder().encode(configuration)
        let object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        #expect(object["allowHTTPOnLoopback"] == nil)
        #expect(object["version"] as? Int == 1)
        let restored = try JSONDecoder().decode(LLMBYOKConfiguration.self, from: encoded)
        #expect(restored == configuration)
        #expect(throws: LLMBYOKConfigurationValidationError.self) { try restored.validate() }
        try restored.validate(allowHTTPOnLoopback: true)
    }

    @Test("Both request encoders honor the local policy without sending it upstream", arguments: LLMBYOKLoopbackHTTPTests.localEndpoints, [false, true])
    func localChatEncoding(endpoint: String, streaming: Bool) throws {
        let configuration = LLMBYOKConfiguration(baseURL: try #require(URL(string: endpoint)))
        #expect(throws: LLMBYOKConfigurationValidationError.self) {
            try LLMChatCompletionsCodec.encode(model: "local-model", messages: [], tools: nil,
                configuration: configuration, stream: streaming)
        }
        let data = try LLMChatCompletionsCodec.encode(model: "local-model",
            messages: [.init(role: .user, content: "Hello")], tools: nil,
            configuration: configuration, stream: streaming, allowHTTPOnLoopback: true)
        let payload = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(payload["model"] as? String == "local-model")
        #expect(payload["stream"] as? Bool == streaming)
        #expect(payload["allowHTTPOnLoopback"] == nil)
        #expect(payload["baseURL"] == nil)
    }

    @Test("Local opt-in never permits remote HTTP or unsafe URL syntax", arguments: [
        "http://example.com/v1/", "http://192.168.1.10:8080/v1/", "http://10.0.0.1/v1/",
        "http://0.0.0.0:8080/v1/", "http://[::]:8080/v1/",
        "http://localhost.example.com/v1/", "http://127.0.0.1.example.com/v1/",
        "http://user:secret@localhost/v1/", "http://localhost/v1/?key=secret",
        "http://localhost/v1/#fragment", "ftp://localhost/v1/"
    ])
    func unsafeEndpoints(endpoint: String) throws {
        let configuration = LLMBYOKConfiguration(baseURL: try #require(URL(string: endpoint)))
        #expect(throws: LLMBYOKConfigurationValidationError.self) {
            try configuration.validate(allowHTTPOnLoopback: true)
        }
        #expect(throws: LLMBYOKConfigurationValidationError.self) {
            try LLMChatCompletionsCodec.encode(model: "local-model", messages: [], tools: nil,
                configuration: configuration, stream: false, allowHTTPOnLoopback: true)
        }
    }
}
