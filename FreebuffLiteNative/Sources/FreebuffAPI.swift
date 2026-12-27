import Foundation

/// An error from the Freebuff API, or a refusal reported by it.
struct APIError: Error, LocalizedError, Sendable {
    let status: Int
    let code: String?
    let message: String

    var errorDescription: String? {
        let text = message.trimmed
        let body = text.isEmpty ? "The request failed." : text
        if let code, !code.isEmpty {
            if status > 0 && status != 200 {
                return "HTTP \(status) \(code): \(body)"
            }
            return "\(code): \(body)"
        }
        if status > 0 && status != 200 {
            return "HTTP \(status): \(body)"
        }
        return body
    }

    /// True for the `FREEBUFF_GATE_CODES` that end the current session.
    /// Sending the message again after a new session admission can succeed.
    var endsSession: Bool {
        guard status == 409 || status == 410 || status == 428, let code else { return false }
        return ["session_expired", "session_superseded", "session_model_mismatch", "waiting_room_required"].contains(code)
    }

    static func from(data: Data, status: Int) -> APIError {
        var code: String?
        var message: String?
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let value = object["error"] as? String {
                code = value
            } else if let value = object["error"] as? [String: Any] {
                if let c = value["code"] as? String { code = c }
                else if let t = value["type"] as? String { code = t }
                if let m = value["message"] as? String { message = m }
            }
            if let value = object["code"] as? String, code == nil { code = value }
            if let value = object["message"] as? String { message = value }
        }
        if message == nil {
            let raw = String(data: data.prefix(400), encoding: .utf8)?.trimmed ?? ""
            if !raw.isEmpty && !raw.hasPrefix("{") && !raw.hasPrefix("<") {
                message = raw
            }
        }
        if message == nil {
            switch status {
            case 401: message = "Your sign-in is not valid. Sign out and sign in again."
            case 403: message = "Freebuff refused this request."
            case 404: message = "The Freebuff API was not found."
            case 429: message = "Too many requests. Wait a moment and try again."
            case 500...599: message = "The Freebuff server had an error. Try again."
            default: message = "The request failed."
            }
        }
        return APIError(status: status, code: code, message: message ?? "The request failed.")
    }

    /// A session admission or poll answered HTTP 200 with a non-active status
    /// (rate_limited, model_unavailable, banned, and so on).
    static func sessionRefusal(_ session: FreeSession) -> APIError {
        let code = (session.error?.nilIfEmpty) ?? session.status
        let text: String
        switch code {
        case "none", "ended":
            text = session.message ?? "The free session ended. Send your message again to start a new one."
        case "superseded":
            text = session.message ?? "Another Freebuff app took over the session. Send your message again to start a new one."
        case "rate_limited", "spend_limited", "ip_capped", "waiting_room_required", "waiting_room_queued":
            text = session.message ?? "Free sessions are busy now. Wait a moment and try again."
        case "model_locked", "model_unavailable":
            text = session.message ?? "This model is not open to free mode for this account. Pick another model."
        case "banned", "country_blocked":
            text = session.message ?? "Freebuff refused a free session for this account."
        default:
            text = session.message ?? "Freebuff refused to start a free session."
        }
        return APIError(status: 0, code: code, message: text)
    }
}

enum LoginPollResult {
    case pending
    case approved(LoginUser)
}

enum StreamEvent: Sendable {
    case text(String)
    case reasoning(String)
}

private struct LoginStatusResponse: Decodable {
    let user: LoginUser
}

struct MeResponse: Decodable {
    let id: String?
    let email: String?
    let name: String?

    enum CodingKeys: String, CodingKey { case id, email, name }

    init(id: String?, email: String?, name: String?) {
        self.id = id
        self.email = email
        self.name = name
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.flexString(.id)
        email = container.flexString(.email)
        name = container.flexString(.name)
    }
}

private struct ChatCompletionRequest: Encodable {
    struct Provider: Encodable {
        let data_collection: String
    }

    struct Metadata: Encodable {
        let run_id: String
        let client_id: String
        let cost_mode: String
    }

    struct StreamOptions: Encodable {
        let include_usage: Bool
    }

    let model: String
    let messages: [WireMessage]
    let provider: Provider
    let codebuff_metadata: Metadata
    let stream: Bool
    let stream_options: StreamOptions
}

/// Talks to Freebuff's public endpoints only:
///
/// - Login (same flow as the Freebuff CLI):
///   `POST https://freebuff.com/api/auth/cli/code`
///   `GET  https://freebuff.com/api/auth/cli/status`
/// - Account: `GET https://www.codebuff.com/api/v1/me`
/// - Free session (fallback mode, no catalog headers):
///   `GET  https://www.codebuff.com/api/v1/freebuff/session`
///   `POST https://www.codebuff.com/api/v1/freebuff/session/admission`
/// - Reply stream (OpenAI-compatible, the endpoint the CLI and SDK use):
///   `POST https://www.codebuff.com/api/v1/chat/completions`
struct FreebuffAPI {
    static let authOrigin = URL(string: "https://freebuff.com")!
    static let apiOrigin = URL(string: "https://www.codebuff.com")!

    let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 120
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    // MARK: URL helpers

    private func makeURL(_ base: URL, _ path: String, query: [URLQueryItem] = []) -> URL {
        var components = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        return components.url ?? base
    }

    private func statusCode(_ response: URLResponse?) -> Int {
        (response as? HTTPURLResponse)?.statusCode ?? 0
    }

    private func decodeSession(_ data: Data, status: Int) throws -> FreeSession {
        do {
            return try JSONDecoder().decode(FreeSession.self, from: data)
        } catch {
            throw APIError(status: status, code: "bad_response", message: "Freebuff sent an unexpected session response.")
        }
    }

    // MARK: Login (device-code flow from cli/src/login)

    /// Starts a browser sign-in. Returns the hosted login URL to open and the
    /// values needed to poll for approval.
    func requestLoginCode(fingerprintId: String) async throws -> LoginCode {
        var request = URLRequest(url: makeURL(Self.authOrigin, "api/auth/cli/code"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["fingerprintId": fingerprintId])
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        guard status == 200 else { throw APIError.from(data: data, status: status) }
        do {
            return try JSONDecoder().decode(LoginCode.self, from: data)
        } catch {
            throw APIError(status: status, code: "bad_response", message: "Freebuff sent an unexpected sign-in response.")
        }
    }

    /// Polls the login code. HTTP 401 means the browser login is still pending.
    func pollLogin(fingerprintId: String, fingerprintHash: String, expiresAt: String) async throws -> LoginPollResult {
        let url = makeURL(Self.authOrigin, "api/auth/cli/status", query: [
            URLQueryItem(name: "fingerprintId", value: fingerprintId),
            URLQueryItem(name: "fingerprintHash", value: fingerprintHash),
            URLQueryItem(name: "expiresAt", value: expiresAt),
        ])
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        if status == 401 { return .pending }
        guard status == 200 else { throw APIError.from(data: data, status: status) }
        do {
            let decoded = try JSONDecoder().decode(LoginStatusResponse.self, from: data)
            guard !decoded.user.authToken.isEmpty else { return .pending }
            return .approved(decoded.user)
        } catch {
            throw APIError(status: status, code: "bad_response", message: "Freebuff sent an unexpected sign-in response.")
        }
    }

    /// Checks a saved token and refreshes the profile.
    func me(token: String) async throws -> MeResponse {
        let url = makeURL(Self.apiOrigin, "api/v1/me", query: [URLQueryItem(name: "fields", value: "id,email,name")])
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        guard status == 200 else { throw APIError.from(data: data, status: status) }
        return (try? JSONDecoder().decode(MeResponse.self, from: data)) ?? MeResponse(id: nil, email: nil, name: nil)
    }

    // MARK: Free session

    func getSession(token: String, instanceID: String) async throws -> FreeSession {
        var request = URLRequest(url: makeURL(Self.apiOrigin, "api/v1/freebuff/session"))
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(instanceID, forHTTPHeaderField: "x-freebuff-instance-id")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        if status == 404 { return FreeSession(status: "none") }
        guard status == 200 else { throw APIError.from(data: data, status: status) }
        return try decodeSession(data, status: status)
    }

    func admitSession(token: String, modelID: String) async throws -> FreeSession {
        var request = URLRequest(url: makeURL(Self.apiOrigin, "api/v1/freebuff/session/admission"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(modelID, forHTTPHeaderField: "x-freebuff-model")
        request.setValue("session", forHTTPHeaderField: "x-freebuff-wallet-spend-limit")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        guard status == 200 else { throw APIError.from(data: data, status: status) }
        return try decodeSession(data, status: status)
    }

    // MARK: Reply stream

    /// Streams one completion. Yields text and reasoning deltas as they arrive.
    func streamChat(token: String, modelID: String, messages: [WireMessage], clientID: String, runID: String) -> AsyncThrowingStream<StreamEvent, Error> {
        let payload = ChatCompletionRequest(
            model: modelID,
            messages: messages,
            provider: ChatCompletionRequest.Provider(data_collection: "deny"),
            codebuff_metadata: ChatCompletionRequest.Metadata(run_id: runID, client_id: clientID, cost_mode: "free"),
            stream: true,
            stream_options: ChatCompletionRequest.StreamOptions(include_usage: true)
        )

        var request = URLRequest(url: makeURL(Self.apiOrigin, "api/v1/chat/completions"))
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("1", forHTTPHeaderField: "x-freebuff-sse-gzip-recovery")
        do {
            request.httpBody = try JSONEncoder().encode(payload)
        } catch {
            return AsyncThrowingStream { continuation in
                continuation.finish(throwing: APIError(status: 0, code: "encode_error", message: "Could not build the request."))
            }
        }

        let urlSession = session
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await urlSession.bytes(for: request)
                    guard let http = response as? HTTPURLResponse else {
                        throw APIError(status: 0, code: "bad_response", message: "Freebuff sent no HTTP response.")
                    }
                    guard http.statusCode == 200 else {
                        var data = Data()
                        var count = 0
                        for try await byte in bytes {
                            data.append(byte)
                            count += 1
                            if count >= 65_536 { break }
                        }
                        throw APIError.from(data: data, status: http.statusCode)
                    }

                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        let trimmed = line.trimmingCharacters(in: .whitespaces)
                        guard trimmed.hasPrefix("data:") else { continue }
                        let payload = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                        if payload.isEmpty { continue }
                        if payload == "[DONE]" { break }
                        guard let data = payload.data(using: .utf8),
                              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                            continue
                        }
                        if let errorValue = object["error"], !(errorValue is NSNull) {
                            throw Self.streamError(errorValue, fallback: object["message"] as? String)
                        }
                        guard let choices = object["choices"] as? [[String: Any]],
                              let first = choices.first,
                              let delta = first["delta"] as? [String: Any] else {
                            continue
                        }
                        if let content = delta["content"] as? String, !content.isEmpty {
                            _ = continuation.yield(.text(content))
                        }
                        if let reasoning = (delta["reasoning_content"] as? String) ?? (delta["reasoning"] as? String), !reasoning.isEmpty {
                            _ = continuation.yield(.reasoning(reasoning))
                        }
                    }
                    continuation.finish()
                } catch {
                    if Task.isCancelled || (error as? URLError)?.code == .cancelled {
                        continuation.finish()
                    } else {
                        continuation.finish(throwing: error)
                    }
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private static func streamError(_ value: Any, fallback: String?) -> APIError {
        if let text = value as? String {
            return APIError(status: 200, code: text, message: fallback ?? "The model returned an error.")
        }
        if let object = value as? [String: Any] {
            let code = (object["code"] as? String) ?? (object["type"] as? String)
            let message = (object["message"] as? String) ?? fallback ?? "The model returned an error."
            return APIError(status: 200, code: code, message: message)
        }
        return APIError(status: 200, code: nil, message: fallback ?? "The model returned an error.")
    }
}
