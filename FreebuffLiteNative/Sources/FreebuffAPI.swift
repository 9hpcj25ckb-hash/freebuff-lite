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
            if let value = object["status"] as? String, code == nil { code = value }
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

    /// A session call answered with a non-active status (rate_limited,
    /// model_locked, waiting_room_queued, banned, and so on), either as HTTP
    /// 200 JSON or as separate 403/409/429 JSON with a `status` field.
    static func sessionRefusal(_ session: FreeSession) -> APIError {
        let code = (session.error?.nilIfEmpty) ?? session.status
        let text: String
        switch code {
        case "none", "ended":
            text = session.message ?? "The free session ended. Send your message again to start a new one."
        case "superseded":
            text = session.message ?? "Another Freebuff app took over the session. Send your message again to start a new one."
        case "rate_limited", "spend_limited", "ip_capped":
            text = session.message ?? "Free sessions are busy now. Wait a moment and try again."
        case "waiting_room_required", "waiting_room_queued", "premium_slot_taken", "purchase_capacity":
            text = session.message ?? "Free sessions are busy now. Wait a moment and try again."
        case "model_locked", "model_unavailable":
            text = session.message ?? "This model is not open to free mode for this account. Pick another model."
        case "purchase_in_use":
            text = session.message ?? "Another session is using this free hour. Wait for it to end, or send again when it is free."
        case "purchase_claim_released":
            text = session.message ?? "The free session changed on the server. Send your message again to start a new one."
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
        // Free-session fields the CLI adds in `extraCodebuffMetadata`
        // (`cli/src/utils/freebuff-session-identity.ts`, `use-send-message.ts`).
        let freebuff_instance_id: String?
        let freebuff_multi_session: String?
        let surface: String?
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
/// - Free session (CLI multi-session fallback flow, no catalog headers):
///   `GET    https://www.codebuff.com/api/v1/freebuff/session`
///   `POST   https://www.codebuff.com/api/v1/freebuff/session/admission`
///   `DELETE https://www.codebuff.com/api/v1/freebuff/session/attempt`
/// - Agent runs (the run id that chat/completions needs):
///   `POST https://www.codebuff.com/api/v1/agent-runs` (`START` / `FINISH`)
/// - Reply stream (OpenAI-compatible, the endpoint the CLI and SDK use):
///   `POST https://www.codebuff.com/api/v1/chat/completions`
/// - Cloud history (read-only, `common/src/desktop-cloud/history.ts`):
///   `GET https://www.codebuff.com/api/v1/cloud/history/projects`
///   `GET https://www.codebuff.com/api/v1/cloud/history/chats`
///   `GET https://www.codebuff.com/api/v1/cloud/history/chats/{id}`
///   `GET https://www.codebuff.com/api/v1/cloud/history/chats/{id}/runs`
///   `GET https://www.codebuff.com/api/v1/cloud/history/runs/{runId}/events`
struct FreebuffAPI {
    static let authOrigin = URL(string: "https://freebuff.com")!
    static let apiOrigin = URL(string: "https://www.codebuff.com")!

    /// The published Freebuff CLI version (`freebuff/cli/release/package.json`).
    /// The CLI sends it as `x-freebuff-client-version`
    /// (`FREEBUFF_CLIENT_VERSION_HEADER`) on session and completion calls.
    static let cliVersion = "0.2.39"
    static let cloudHistoryPath = "api/v1/cloud/history"

    let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 120
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    // MARK: URL and header helpers

    private func makeURL(_ base: URL, _ path: String, query: [URLQueryItem] = []) -> URL {
        var components = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        return components.url ?? base
    }

    private func statusCode(_ response: URLResponse?) -> Int {
        (response as? HTTPURLResponse)?.statusCode ?? 0
    }

    private func pathSegment(_ value: String) -> String {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/?#")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    private func applyHeaders(_ headers: [String: String], to request: inout URLRequest) {
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
    }

    /// Headers the CLI sends on every `requestFreebuffSession` call
    /// (`cli/src/utils/freebuff-session-api.ts`), fallback mode (no catalog
    /// headers): bearer token, CLI client version, multi-session and
    /// purchase-continuity flags, instance id, and per-method extras.
    private func sessionHeaders(
        token: String,
        claimID: String,
        multiSession: Bool,
        method: String,
        attemptID: String?
    ) -> [String: String] {
        var headers: [String: String] = [
            "Authorization": "Bearer \(token)",
            "Accept": "application/json",
            "x-freebuff-client-version": Self.cliVersion,
        ]
        if multiSession {
            headers["x-freebuff-multi-session"] = "1"
            headers["x-freebuff-purchase-continuity"] = "1"
            headers["x-freebuff-instance-id"] = claimID
            if method != "GET", let attemptID, !attemptID.isEmpty {
                headers["x-freebuff-desktop-attempt-id"] = attemptID
            }
        }
        if method == "GET" {
            headers["x-freebuff-heartbeat"] = "1"
            headers["x-freebuff-include-unused-rate-limits"] = "1"
        }
        return headers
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

    // MARK: Free session (CLI multi-session flow)

    /// Reads session state. HTTP 404 means "no session" (`{status: 'none'}`).
    func getSession(token: String, claimID: String, multiSession: Bool = true) async throws -> FreeSession {
        var request = URLRequest(url: makeURL(Self.apiOrigin, "api/v1/freebuff/session"))
        request.httpMethod = "GET"
        applyHeaders(
            sessionHeaders(token: token, claimID: claimID, multiSession: multiSession, method: "GET", attemptID: nil),
            to: &request
        )
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        if status == 404 { return FreeSession(status: "none") }
        return try sessionResult(data: data, status: status)
    }

    /// Claims an hour of a free session for `modelID` on the claim id.
    func admitSession(token: String, modelID: String, claimID: String, attemptID: String?, multiSession: Bool = true) async throws -> FreeSession {
        var request = URLRequest(url: makeURL(Self.apiOrigin, "api/v1/freebuff/session/admission"))
        request.httpMethod = "POST"
        var headers = sessionHeaders(token: token, claimID: claimID, multiSession: multiSession, method: "POST", attemptID: attemptID)
        headers["x-freebuff-model"] = modelID
        headers["x-freebuff-wallet-spend-limit"] = "session"
        applyHeaders(headers, to: &request)
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        if status == 404 || status == 405 {
            throw APIError(status: status, code: "session_admission_unsupported", message: "This server did not accept a free-session admission. Try again in a moment.")
        }
        return try sessionResult(data: data, status: status)
    }

    /// Ends the session on the claim: `/session/attempt` when the claim has a
    /// CLI attempt id, `/session` otherwise (CLI `sessionEndpoint`).
    func releaseSession(token: String, claimID: String, attemptID: String?, multiSession: Bool = true) async throws -> FreeSession {
        let path = (multiSession && attemptID?.isEmpty == false)
            ? "api/v1/freebuff/session/attempt"
            : "api/v1/freebuff/session"
        var request = URLRequest(url: makeURL(Self.apiOrigin, path))
        request.httpMethod = "DELETE"
        applyHeaders(
            sessionHeaders(token: token, claimID: claimID, multiSession: multiSession, method: "DELETE", attemptID: attemptID),
            to: &request
        )
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        if status == 404 { return FreeSession(status: "none") }
        return try sessionResult(data: data, status: status)
    }

    /// Session responses are HTTP 200 JSON with a `status` field. Refusals
    /// (`country_blocked`, `banned`, `model_locked`, `rate_limited`, ...) can
    /// also arrive as JSON with a non-200 code and the same shape.
    private func sessionResult(data: Data, status: Int) throws -> FreeSession {
        let decoder = JSONDecoder()
        if status == 200 {
            do {
                return try decoder.decode(FreeSession.self, from: data)
            } catch {
                throw APIError(status: status, code: "bad_response", message: "Freebuff sent an unexpected session response.")
            }
        }
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let rawStatus = object["status"] as? String, !rawStatus.isEmpty,
           object["error"] == nil,
           let parsed = try? decoder.decode(FreeSession.self, from: data) {
            return parsed
        }
        throw APIError.from(data: data, status: status)
    }

    // MARK: Agent runs (sdk/src/impl/database.ts startAgentRun / finishAgentRun)

    /// Creates the run that chat/completions needs. The SDK sends
    /// `{action: "START", agentId, ancestorRunIds: []}` and reads `runId`.
    func startAgentRun(token: String, agentID: String) async throws -> String {
        var request = URLRequest(url: makeURL(Self.apiOrigin, "api/v1/agent-runs"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "action": "START",
            "agentId": agentID,
            "ancestorRunIds": [String](),
        ])
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        guard status == 200 else { throw APIError.from(data: data, status: status) }
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let runID = (object["runId"] as? String)?.trimmed, !runID.isEmpty {
            return runID
        }
        throw APIError(status: status, code: "run_not_started", message: "Freebuff did not return a run id.")
    }

    /// Marks the run finished. Best effort: a failure here does not change the reply.
    func finishAgentRun(token: String, runID: String, status: String, errorMessage: String?) async {
        var request = URLRequest(url: makeURL(Self.apiOrigin, "api/v1/agent-runs"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        var body: [String: Any] = [
            "action": "FINISH",
            "runId": runID,
            "status": status,
            "totalSteps": 1,
            "directCredits": 0,
            "totalCredits": 0,
            "steps": [Any](),
        ]
        if let errorMessage, !errorMessage.isEmpty {
            body["errorMessage"] = String(errorMessage.prefix(4000))
        }
        guard let payload = try? JSONSerialization.data(withJSONObject: body) else { return }
        request.httpBody = payload
        _ = try? await session.data(for: request)
    }

    // MARK: Reply stream

    /// Streams one completion. Yields text and reasoning deltas as they arrive.
    /// `sessionID` is the admitted free-session instance id; the CLI adds it
    /// to `codebuff_metadata` with the multi-session flag and `surface: "cli"`.
    func streamChat(
        token: String,
        modelID: String,
        messages: [WireMessage],
        clientID: String,
        runID: String,
        sessionID: String
    ) -> AsyncThrowingStream<StreamEvent, Error> {
        let multiSession = sessionID.hasPrefix("cli:")
        let payload = ChatCompletionRequest(
            model: modelID,
            messages: messages,
            provider: ChatCompletionRequest.Provider(data_collection: "deny"),
            codebuff_metadata: ChatCompletionRequest.Metadata(
                run_id: runID,
                client_id: clientID,
                cost_mode: "free",
                freebuff_instance_id: sessionID.nilIfEmpty,
                freebuff_multi_session: multiSession ? "1" : nil,
                surface: multiSession ? "cli" : nil
            ),
            stream: true,
            stream_options: ChatCompletionRequest.StreamOptions(include_usage: true)
        )

        var request = URLRequest(url: makeURL(Self.apiOrigin, "api/v1/chat/completions"))
        request.httpMethod = "POST"
        request.timeoutInterval = 300
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("1", forHTTPHeaderField: "x-freebuff-sse-gzip-recovery")
        request.setValue(Self.cliVersion, forHTTPHeaderField: "x-freebuff-client-version")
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

    // MARK: Cloud history (read-only)

    /// GET a Cloud history path with the two headers the official Cloud
    /// history client sends: bearer token and `x-freebuff-device-chats: 1`.
    private func cloudGet<T: Decodable>(_ path: String, query: [URLQueryItem] = [], token: String) async throws -> T {
        var request = URLRequest(url: makeURL(Self.apiOrigin, "\(Self.cloudHistoryPath)/\(path)", query: query))
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("1", forHTTPHeaderField: "x-freebuff-device-chats")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        let status = statusCode(response)
        guard status == 200 else { throw APIError.from(data: data, status: status) }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError(status: status, code: "bad_response", message: "Freebuff sent an unexpected Cloud history response.")
        }
    }

    /// Follows `nextCursor` pages. Stops on a missing or repeated cursor and
    /// after `maxPages` pages.
    private func cloudPages<T: Decodable>(
        _ path: String,
        limit: Int,
        maxPages: Int,
        token: String
    ) async throws -> [T] {
        var all: [T] = []
        var cursor: String?
        var seen = Set<String>()
        for _ in 0..<maxPages {
            var query = [URLQueryItem(name: "limit", value: String(limit))]
            if let cursor, !cursor.isEmpty {
                query.append(URLQueryItem(name: "cursor", value: cursor))
            }
            let page: CloudHistoryPage<T> = try await cloudGet(path, query: query, token: token)
            all.append(contentsOf: page.items)
            guard let next = page.nextCursor?.trimmed, !next.isEmpty, seen.insert(next).inserted else { break }
            cursor = next
        }
        return all
    }

    func cloudProjects(token: String) async throws -> [CloudProject] {
        try await cloudPages("projects", limit: 50, maxPages: 20, token: token)
    }

    func cloudChats(token: String) async throws -> [CloudChatSummary] {
        try await cloudPages("chats", limit: 50, maxPages: 20, token: token)
    }

    func cloudChat(token: String, id: String) async throws -> CloudChatSummary {
        try await cloudGet("chats/\(pathSegment(id))", token: token)
    }

    func cloudRuns(token: String, chatID: String) async throws -> [CloudRun] {
        try await cloudPages("chats/\(pathSegment(chatID))/runs", limit: 50, maxPages: 20, token: token)
    }

    func cloudEvents(token: String, runID: String) async throws -> [CloudEvent] {
        try await cloudPages("runs/\(pathSegment(runID))/events", limit: 500, maxPages: 40, token: token)
    }
}
