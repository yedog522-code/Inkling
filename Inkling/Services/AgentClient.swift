import Foundation

enum AgentEndpointError: Error, Equatable, LocalizedError {
    case empty
    case notHTTPS
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .empty:
            return "请先在设置中填写接口 URL。"
        case .notHTTPS:
            return "接口需要使用 https。"
        case .invalidURL:
            return "接口 URL 无法识别，请检查后再试。"
        }
    }
}

enum AgentEndpoint {
    static func chatCompletionsURL(from raw: String) -> Result<URL, AgentEndpointError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failure(.empty) }
        guard var components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              let host = components.host,
              !host.isEmpty
        else {
            return .failure(.invalidURL)
        }
        guard scheme == "https" else { return .failure(.notHTTPS) }

        var path = components.path
        if path == "/" {
            path = ""
        }
        if path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        if !path.contains("chat/completions") {
            if path.isEmpty {
                path = "/chat/completions"
            } else {
                path += "/chat/completions"
            }
        }
        components.scheme = "https"
        components.path = path
        guard let url = components.url else { return .failure(.invalidURL) }
        return .success(url)
    }
}

struct AgentResult: Equatable {
    var category: String
    var summary: String
    var nextStep: String
}

enum AgentResponseParser {
    static func parse(content: String) -> AgentResult? {
        let stripped = stripFences(content)
        if let result = decode(stripped) {
            return result
        }
        guard let start = stripped.firstIndex(of: "{"),
              let end = stripped.lastIndex(of: "}"),
              start < end
        else {
            return nil
        }
        return decode(String(stripped[start...end]))
    }

    private static func stripFences(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix("```") else { return text }
        if let newline = text.firstIndex(of: "\n") {
            text = String(text[text.index(after: newline)...])
        }
        if let fence = text.range(of: "```", options: .backwards) {
            text = String(text[..<fence.lowerBound])
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decode(_ text: String) -> AgentResult? {
        guard let data = text.data(using: .utf8) else { return nil }
        guard let payload = try? JSONDecoder().decode(AgentPayload.self, from: data) else { return nil }
        let category = payload.category.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = payload.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let nextStep = payload.nextStep.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !category.isEmpty, !summary.isEmpty, !nextStep.isEmpty else { return nil }
        return AgentResult(category: category, summary: summary, nextStep: nextStep)
    }
}

enum SecretRedaction {
    static func redact(_ text: String, secret: String) -> String {
        let trimmed = secret.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else { return text }
        return text.replacingOccurrences(of: trimmed, with: "••••")
    }
}

private struct AgentPayload: Decodable {
    var category: String
    var summary: String
    var nextStep: String

    enum CodingKeys: String, CodingKey {
        case category
        case summary
        case nextStep
        case nextStepSnake = "next_step"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        category = try container.decode(String.self, forKey: .category)
        summary = try container.decode(String.self, forKey: .summary)
        if let camel = try container.decodeIfPresent(String.self, forKey: .nextStep) {
            nextStep = camel
        } else {
            nextStep = try container.decode(String.self, forKey: .nextStepSnake)
        }
    }
}

enum AgentFailure: Error, Equatable {
    case notConfigured(String)
    case endpoint(AgentEndpointError)
    case transport(String)
    case badStatus(Int, String)
    case unreadable
    case unparsed

    var message: String {
        switch self {
        case .notConfigured(let message), .transport(let message):
            return message
        case .endpoint(let error):
            return error.localizedDescription
        case .badStatus(let code, let detail):
            return "整理失败（\(code)）：\(detail)"
        case .unreadable:
            return "无法读取服务返回的内容。"
        case .unparsed:
            return "无法解析 agent 返回的结果。"
        }
    }
}

struct AgentClient: Sendable {
    var session: URLSession

    init(session: URLSession = AgentClient.makeSession()) {
        self.session = session
    }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 45
        configuration.timeoutIntervalForResource = 60
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }

    func analyze(text: String, settings: AgentRequestSettings) async -> Result<AgentResult, AgentFailure> {
        let model = settings.model.trimmingCharacters(in: .whitespacesAndNewlines)
        let apiKey = settings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let endpoint = settings.endpointURL.trimmingCharacters(in: .whitespacesAndNewlines)
        var missing: [String] = []
        if endpoint.isEmpty { missing.append("接口 URL") }
        if model.isEmpty { missing.append("模型") }
        if apiKey.isEmpty { missing.append("API Key") }
        if !missing.isEmpty {
            return .failure(.notConfigured("尚未配置\(missing.joined(separator: "、"))。请到设置中补上后再试。"))
        }

        let url: URL
        switch AgentEndpoint.chatCompletionsURL(from: endpoint) {
        case .success(let value):
            url = value
        case .failure(let error):
            return .failure(.endpoint(error))
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let payload = ChatCompletionRequest(
            model: model,
            temperature: 0.3,
            messages: [
                .init(role: "system", content: Self.systemPrompt),
                .init(role: "user", content: text),
            ]
        )
        do {
            request.httpBody = try JSONEncoder().encode(payload)
        } catch {
            return .failure(.unreadable)
        }

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .failure(.unreadable)
            }
            guard (200 ... 299).contains(http.statusCode) else {
                let detail = Self.serverMessage(from: data, redacting: apiKey)
                return .failure(.badStatus(http.statusCode, detail))
            }
            guard let content = Self.messageContent(from: data) else {
                return .failure(.unreadable)
            }
            guard let result = AgentResponseParser.parse(content: content) else {
                return .failure(.unparsed)
            }
            return .success(result)
        } catch is CancellationError {
            return .failure(.transport("整理超时，请重试。"))
        } catch let error as URLError where error.code == .cancelled {
            return .failure(.transport("整理超时，请重试。"))
        } catch {
            return .failure(.transport("网络没有连上，请检查网络后再试。"))
        }
    }

    static let systemPrompt = """
    你是点子整理助手。用户会给你一条闪念。请只输出一个 JSON 对象，不要使用 Markdown，也不要输出其它文字。字段必须是：
    {"category":"2到6个字的分类","summary":"不超过40字的一句话总结","nextStep":"一个具体可执行的下一步，不超过40字"}
    """

    private static func messageContent(from data: Data) -> String? {
        guard let response = try? JSONDecoder().decode(ChatCompletionResponse.self, from: data) else {
            return nil
        }
        let content = response.choices?.first?.message?.content?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let content, !content.isEmpty else { return nil }
        return content
    }

    private static func serverMessage(from data: Data, redacting secret: String) -> String {
        struct Envelope: Decodable {
            struct APIError: Decodable {
                var message: String?
            }

            var error: APIError?
        }
        let decoded = (try? JSONDecoder().decode(Envelope.self, from: data))?.error?.message
        let raw = decoded ?? String(data: data, encoding: .utf8) ?? ""
        let cleaned = SecretRedaction.redact(raw, secret: secret)
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty {
            return "服务返回了错误。"
        }
        return String(cleaned.prefix(120))
    }
}

private struct ChatCompletionRequest: Encodable {
    struct Message: Encodable {
        var role: String
        var content: String
    }

    var model: String
    var temperature: Double
    var messages: [Message]
}

private struct ChatCompletionResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            var content: String?
        }

        var message: Message?
    }

    var choices: [Choice]?
}
