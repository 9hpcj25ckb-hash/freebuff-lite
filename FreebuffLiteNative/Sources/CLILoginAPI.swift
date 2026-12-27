import Foundation

enum LoginPollResult {
    case pending
    case approved(LoginUser)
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

/// The optional browser-code sign-in from the Freebuff CLI
/// (`/api/auth/cli/code` and `/api/auth/cli/status`), kept as an alternate
/// sign-in for accounts whose web sign-in cannot run inside the app browser.
struct CLILoginAPI {
    static let authOrigin = URL(string: "https://freebuff.com")!
    static let apiOrigin = URL(string: "https://www.codebuff.com")!

    let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    private func makeURL(_ base: URL, _ path: String, query: [URLQueryItem] = []) -> URL {
        var components = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        return components.url ?? base
    }

    private func statusCode(_ response: URLResponse?) -> Int {
        (response as? HTTPURLResponse)?.statusCode ?? 0
    }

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
}
