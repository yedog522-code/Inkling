import XCTest
@testable import Inkling

final class AgentParsingTests: XCTestCase {
    func testAppendsChatCompletionsPath() throws {
        let url = try AgentEndpoint.chatCompletionsURL(from: "https://api.openai.com/v1").get()
        XCTAssertEqual(url.absoluteString, "https://api.openai.com/v1/chat/completions")
    }

    func testNormalizesTrailingSlash() throws {
        let url = try AgentEndpoint.chatCompletionsURL(from: "https://api.openai.com/v1/").get()
        XCTAssertEqual(url.absoluteString, "https://api.openai.com/v1/chat/completions")
    }

    func testLeavesCompleteURL() throws {
        let raw = "https://example.com/v1/chat/completions"
        let url = try AgentEndpoint.chatCompletionsURL(from: raw).get()
        XCTAssertEqual(url.absoluteString, raw)
    }

    func testKeepsQueryOnCompleteURL() throws {
        let raw = "https://example.com/openai/chat/completions?api-version=2024-10-21"
        let url = try AgentEndpoint.chatCompletionsURL(from: raw).get()
        XCTAssertEqual(url.absoluteString, raw)
    }

    func testRejectsHTTP() {
        let result = AgentEndpoint.chatCompletionsURL(from: "http://api.openai.com/v1")
        guard case .failure(.notHTTPS) = result else {
            return XCTFail("应该拒绝 http")
        }
    }

    func testRejectsEmptyURL() {
        let result = AgentEndpoint.chatCompletionsURL(from: "  ")
        guard case .failure(.empty) = result else {
            return XCTFail("应该拒绝空地址")
        }
    }

    func testParsesJSON() throws {
        let result = try XCTUnwrap(
            AgentResponseParser.parse(content: #"{"category":"产品","summary":"先做输入","nextStep":"画出主界面"}"#)
        )
        XCTAssertEqual(result.category, "产品")
        XCTAssertEqual(result.summary, "先做输入")
        XCTAssertEqual(result.nextStep, "画出主界面")
    }

    func testParsesFencedJSONAndSnakeCase() throws {
        let raw = """
        ```json
        {"category":"生活","summary":"周末去散步","next_step":"把鞋准备好"}
        ```
        """
        let result = try XCTUnwrap(AgentResponseParser.parse(content: raw))
        XCTAssertEqual(result.category, "生活")
        XCTAssertEqual(result.nextStep, "把鞋准备好")
    }

    func testRejectsProse() {
        XCTAssertNil(AgentResponseParser.parse(content: "好的，我来帮你整理。"))
    }

    func testRedactsAPIKey() {
        let secret = "sk-test-secret"
        let redacted = SecretRedaction.redact("invalid key sk-test-secret", secret: secret)
        XCTAssertFalse(redacted.contains(secret))
        XCTAssertTrue(redacted.contains("••••"))
    }
}
