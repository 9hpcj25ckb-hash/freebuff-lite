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
}

// MARK: - Workspace auth and model catalog

struct WorkspaceUser: Decodable, Equatable {
    let id: String
    let name: String?
    let email: String?

    enum CodingKeys: String, CodingKey { case id, name, email }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.flexString(.id) ?? ""
        name = container.flexString(.name)
        email = container.flexString(.email)
    }
}

struct WorkspaceAuthResponse: Decodable {
    let user: WorkspaceUser?
    let pending: Bool?
    let staging: Bool?

    enum CodingKeys: String, CodingKey { case user, pending, staging }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        user = try? container.decode(WorkspaceUser.self, forKey: .user)
        pending = try? container.decode(Bool.self, forKey: .pending)
        staging = try? container.decode(Bool.self, forKey: .staging)
    }
}

struct ModelRow: Decodable {
    let key: String
    let handle: String
    let displayName: String
    let tagline: String
    let access: String
    let opensAt: Double?
    let sortOrder: Double
    let premium: Bool

    enum CodingKeys: String, CodingKey {
        case key, handle, displayName, tagline, access, opensAt, sortOrder, premium
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = container.flexString(.key) ?? ""
        handle = container.flexString(.handle) ?? ""
        displayName = container.flexString(.displayName) ?? ""
        tagline = container.flexString(.tagline) ?? ""
        access = (container.flexString(.access) ?? "").lowercased()
        opensAt = container.flexDouble(.opensAt)
        sortOrder = container.flexDouble(.sortOrder) ?? 0
        premium = container.flexBool(.premium) ?? false
    }
}

struct ModelCatalogResponse: Decodable {
    let issuedAt: Double?
    let rows: [ModelRow]

    enum CodingKeys: String, CodingKey { case issuedAt, rows }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        issuedAt = container.flexDouble(.issuedAt)
        rows = (try? container.decode([ModelRow].self, forKey: .rows)) ?? []
    }

    /// Rows that are open right now: `access == "open"`, opened already, with a
    /// non-empty key. Locked and coming-soon rows are never offered.
    func openOptions(now: Date = Date()) -> [ModelOption] {
        let stamp = issuedAt ?? now.timeIntervalSince1970 * 1000
        return rows
            .filter { row in
                guard !row.key.isEmpty, row.access == "open" else { return false }
                if let opensAt = row.opensAt, opensAt > stamp { return false }
                return true
            }
            .sorted { lhs, rhs in
                if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
            }
            .map { row in
                ModelOption(
                    key: row.key,
                    wire: row.handle.nilIfEmpty ?? row.key,
                    name: row.displayName.nilIfEmpty ?? row.key,
                    tagline: row.tagline,
                    catalog: ModelOption.isCatalogKey(row.key),
                    premium: row.premium,
                    isOpen: true
                )
            }
    }
}

// MARK: - Cloud attachment and Buffy

struct CloudAttachmentSession: Decodable {
    let model: String?
    let instanceId: String?
    let expiresAt: String?

    enum CodingKeys: String, CodingKey { case model, instanceId, expiresAt }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        model = container.flexString(.model)
        instanceId = container.flexString(.instanceId)
        expiresAt = container.flexString(.expiresAt)
    }
}

/// `GET /api/workspace/cloud/history/chats/{id}/attachment`.
struct CloudAttachment: Decodable {
    let chat: CloudChatSummary?
    let instanceId: String?
    let session: CloudAttachmentSession?

    enum CodingKeys: String, CodingKey { case chat, instanceId, session }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        chat = try? container.decode(CloudChatSummary.self, forKey: .chat)
        instanceId = container.flexString(.instanceId)
        session = try? container.decode(CloudAttachmentSession.self, forKey: .session)
    }
}

struct BuffyOnboarding: Decodable, Equatable {
    let stage: String?
    let beforeFirstMessage: Bool?

    enum CodingKeys: String, CodingKey { case stage, beforeFirstMessage }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        stage = container.flexString(.stage)
        beforeFirstMessage = container.flexBool(.beforeFirstMessage)
    }
}

/// `GET /api/workspace/cloud/buffy` and `POST /api/workspace/cloud/buffy/greet`.
struct BuffyInfo: Decodable, Equatable {
    let chatId: String?
    let started: Bool?
    let onboarding: BuffyOnboarding?

    enum CodingKeys: String, CodingKey { case chatId, started, onboarding }

    init(chatId: String?, started: Bool?, onboarding: BuffyOnboarding?) {
        self.chatId = chatId
        self.started = started
        self.onboarding = onboarding
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        chatId = container.flexString(.chatId)
        started = container.flexBool(.started)
        onboarding = try? container.decode(BuffyOnboarding.self, forKey: .onboarding)
    }
}

// MARK: - Usage

struct FreebuffDailyMeter: Decodable {
    let limit: Double?
    let spent: Double?
    let remaining: Double?
    let resetAt: String?
    let note: String?

    enum CodingKeys: String, CodingKey { case limit, spent, remaining, resetAt, note }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        limit = container.flexDouble(.limit)
        spent = container.flexDouble(.spent)
        remaining = container.flexDouble(.remaining)
        resetAt = container.flexString(.resetAt)
        note = container.flexString(.note)
    }
}

struct FreebuffBucks: Decodable {
    let balance: Double?
    let daily: FreebuffDailyMeter?
    let planId: String?
    let quietDailyMeter: Bool?
    let quotaExempt: Bool?

    enum CodingKeys: String, CodingKey {
        case balance, daily, planId, quietDailyMeter, quotaExempt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        balance = container.flexDouble(.balance)
        daily = try? container.decode(FreebuffDailyMeter.self, forKey: .daily)
        planId = container.flexString(.planId)
        quietDailyMeter = container.flexBool(.quietDailyMeter)
        quotaExempt = container.flexBool(.quotaExempt)
    }
}

struct SubscriptionUsage: Decodable {
    let dayUsed: Double?
    let dayLimit: Double?
    let dayPremiumUsed: Double?
    let dayPremiumLimit: Double?
    let freeDayUsed: Double?
    let freeDayLimit: Double?
    let fiveDayUsed: Double?
    let fiveDayLimit: Double?
    let monthUsed: Double?
    let monthLimit: Double?
    let dayResetAt: String?
    let periodEndsAt: String?

    enum CodingKeys: String, CodingKey {
        case dayUsed, dayLimit, dayPremiumUsed, dayPremiumLimit, freeDayUsed, freeDayLimit
        case fiveDayUsed, fiveDayLimit, monthUsed, monthLimit, dayResetAt, periodEndsAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dayUsed = container.flexDouble(.dayUsed)
        dayLimit = container.flexDouble(.dayLimit)
        dayPremiumUsed = container.flexDouble(.dayPremiumUsed)
        dayPremiumLimit = container.flexDouble(.dayPremiumLimit)
        freeDayUsed = container.flexDouble(.freeDayUsed)
        freeDayLimit = container.flexDouble(.freeDayLimit)
        fiveDayUsed = container.flexDouble(.fiveDayUsed)
        fiveDayLimit = container.flexDouble(.fiveDayLimit)
        monthUsed = container.flexDouble(.monthUsed)
        monthLimit = container.flexDouble(.monthLimit)
        dayResetAt = container.flexString(.dayResetAt)
        periodEndsAt = container.flexString(.periodEndsAt)
    }
}

struct SubscriptionTier: Decodable {
    let id: String?
    let displayName: String?
    let current: Bool?

    enum CodingKeys: String, CodingKey { case id, displayName, current }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.flexString(.id)
        displayName = container.flexString(.displayName)
        current = container.flexBool(.current)
    }
}

struct FreebuffSubscription: Decodable {
    let tierId: String?
    let paymentFailedTierId: String?
    let usage: SubscriptionUsage?
    let tiers: [SubscriptionTier]?
    let blockedBy: String?

    enum CodingKeys: String, CodingKey {
        case tierId, paymentFailedTierId, usage, tiers, blockedBy
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tierId = container.flexString(.tierId)
        paymentFailedTierId = container.flexString(.paymentFailedTierId)
        usage = try? container.decode(SubscriptionUsage.self, forKey: .usage)
        tiers = try? container.decode([SubscriptionTier].self, forKey: .tiers)
        blockedBy = container.flexString(.blockedBy)
    }
}

/// `GET /api/web/freebuff-session` (directly, or wrapped in `{session}`).
struct FreebuffSession: Decodable {
    let status: String
    let instanceId: String?
    let model: String?
    let expiresAt: String?
    let accessTier: String?
    let freebucks: FreebuffBucks?
    let subscription: FreebuffSubscription?
    let quietDailyMeter: Bool?
    let error: String?
    let message: String?

    enum CodingKeys: String, CodingKey {
        case status, instanceId, model, expiresAt, accessTier, freebucks, subscription
        case quietDailyMeter, error, message, session
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let statusMissing = (try? container.decodeNil(forKey: .status)) ?? true
        if statusMissing, let nested = try? container.decode(FreebuffSession.self, forKey: .session) {
            self = nested
            return
        }
        status = (container.flexString(.status) ?? "none").lowercased()
        instanceId = container.flexString(.instanceId)
        model = container.flexString(.model)
        expiresAt = container.flexString(.expiresAt)
        accessTier = container.flexString(.accessTier)
        freebucks = try? container.decode(FreebuffBucks.self, forKey: .freebucks)
        subscription = try? container.decode(FreebuffSubscription.self, forKey: .subscription)
        quietDailyMeter = container.flexBool(.quietDailyMeter)
        error = container.flexString(.error)
        message = container.flexString(.message)
    }
}

struct UsageSummaryStreak: Decodable {
    let current: Double?
    let longest: Double?
    let todayUsed: Bool?

    enum CodingKeys: String, CodingKey { case current, longest, todayUsed }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        current = container.flexDouble(.current)
        longest = container.flexDouble(.longest)
        todayUsed = container.flexBool(.todayUsed)
    }
}

struct UsageSummaryRecent: Decodable {
    let days: Double?
    let messages: Double?
    let totalTokens: Double?
    let inputTokens: Double?
    let cacheReadTokens: Double?
    let outputTokens: Double?

    enum CodingKeys: String, CodingKey {
        case days, messages, totalTokens, inputTokens, cacheReadTokens, outputTokens
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        days = container.flexDouble(.days)
        messages = container.flexDouble(.messages)
        totalTokens = container.flexDouble(.totalTokens)
        inputTokens = container.flexDouble(.inputTokens)
        cacheReadTokens = container.flexDouble(.cacheReadTokens)
        outputTokens = container.flexDouble(.outputTokens)
    }
}

struct UsageSummaryLifetime: Decodable {
    let days: Double?
    let totalTokens: Double?
    let costUsd: Double?

    enum CodingKeys: String, CodingKey { case days, totalTokens, costUsd }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        days = container.flexDouble(.days)
        totalTokens = container.flexDouble(.totalTokens)
        costUsd = container.flexDouble(.costUsd)
    }
}

/// `GET /api/web/usage-summary`.
struct UsageSummary: Decodable {
    let activeDates: [String]
    let todayDateKey: String?
    let windowDays: Double?
    let timeZone: String?
    let streak: UsageSummaryStreak?
    let allTimeActiveDays: Double?
    let recent: UsageSummaryRecent?
    let lifetime: UsageSummaryLifetime?

    enum CodingKeys: String, CodingKey {
        case activeDates, todayDateKey, windowDays, timeZone, streak
        case allTimeActiveDays, recent, lifetime
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        activeDates = (try? container.decode([String].self, forKey: .activeDates)) ?? []
        todayDateKey = container.flexString(.todayDateKey)
        windowDays = container.flexDouble(.windowDays)
        timeZone = container.flexString(.timeZone)
        streak = try? container.decode(UsageSummaryStreak.self, forKey: .streak)
        allTimeActiveDays = container.flexDouble(.allTimeActiveDays)
        recent = try? container.decode(UsageSummaryRecent.self, forKey: .recent)
        lifetime = try? container.decode(UsageSummaryLifetime.self, forKey: .lifetime)
    }
}

// MARK: - Cloud send

struct CloudSendBody: Encodable {
    let gate: Bool
    let run: CloudSendRun
    let admission: CloudSendAdmission
}

struct CloudSendRun: Encodable {
    let workspaceId: String
    let runId: String
    let instanceId: String
    let prompt: String
    let model: String
    let agentMode: String
    let injectAgentsMd: Bool
    let projectId: String?
}

struct CloudSendAdmission: Encodable {
    let wire: String
    let model: String
    let attemptId: String
    let walletLimit: Int
    let catalog: Bool
    let release: String?
}

struct CloudSendRefusal: Decodable {
    let status: String?
    let message: String?
    let resetAt: String?
    let retryAfterMs: Double?

    enum CodingKeys: String, CodingKey { case status, code, error, message, resetAt, retryAfterMs }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let statusValue = container.flexString(.status) ?? container.flexString(.code)
        let errorValue = container.flexString(.error)
        status = statusValue ?? errorValue
        let rawMessage = container.flexString(.message)
        if let rawMessage, rawMessage != status {
            message = rawMessage
        } else if statusValue != nil, let errorValue, errorValue != statusValue {
            message = errorValue
        } else {
            message = nil
        }
        resetAt = container.flexString(.resetAt)
        retryAfterMs = container.flexDouble(.retryAfterMs)
    }

    var userMessage: String {
        if let message = message?.trimmed, !message.isEmpty { return message }
        switch (status ?? "").lowercased() {
        case "consent_required":
            return "This session needs hours from your wallet."
        case "rate_limited":
            return "You've reached this model's limit. Try another model, or wait a moment and try again. Models marked free in the picker still work."
        case "spend_limited":
            return "Your spending limit for this session is reached. Try again later or choose another model."
        case "model_locked":
            return "Your active session is using another model. End it or pick the same model."
        case "model_unavailable":
            return "This model is not available right now. Pick another model."
        case "ip_capped":
            return "Too many people are already using Freebuff from your network. Try again in a few minutes."
        case "banned", "country_blocked":
            return "Freebuff does not allow sessions for this account."
        case "premium_slot_taken", "purchase_in_use", "purchase_capacity":
            return "Free sessions are busy now. Wait a moment and try again."
        default:
            return "Couldn't start this session. Try again or choose another model."
        }
    }
}

struct CloudSendResponse: Decodable {
    let kind: String
    let instanceId: String?
    let model: String?
    let admission: CloudSendRefusal?

    enum CodingKeys: String, CodingKey { case kind, instanceId, model, admission }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = (container.flexString(.kind) ?? "").lowercased()
        instanceId = container.flexString(.instanceId)
        model = container.flexString(.model)
        admission = try? container.decode(CloudSendRefusal.self, forKey: .admission)
    }
}

/// One page of a Cloud run stream (`data:` frame) or poll response.
struct CloudStreamPage: Decodable {
    let events: [CloudEvent]
    let status: String
    let error: String?
    let rotate: Bool?

    enum CodingKeys: String, CodingKey { case v, events, status, error, rotate }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let version = container.flexInt64(.v), version != 1 {
            throw APIError(status: 0, code: "bad_stream", message: "Freebuff sent an unexpected stream frame.")
        }
        events = (try? container.decode([CloudEvent].self, forKey: .events)) ?? []
        status = (container.flexString(.status) ?? "").lowercased()
        error = container.flexString(.error)
        rotate = try? container.decode(Bool.self, forKey: .rotate)
    }
}

// MARK: - Web API client (freebuff.com, cookie auth with bearer fallback)

/// Talks to the freebuff.com web workspace API. Requests carry the same
/// freebuff.com session cookies as the web app. When no web session cookie is
/// stored, the optional CLI token is sent as a bearer token instead.
struct WebAPI {
    static let origin = URL(string: "https://freebuff.com")!
    static let historyPath = "api/workspace/cloud/history"

    var token: String?
    /// When true, use the bearer token even if web cookies are stored (used to
    /// check a fresh browser-code sign-in).
    var forceBearer: Bool = false
    let session: URLSession

    init(token: String? = nil, forceBearer: Bool = false) {
        self.token = token
        self.forceBearer = forceBearer
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 60
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpCookieStorage = HTTPCookieStorage.shared
        configuration.httpShouldSetCookies = true
        configuration.httpCookieAcceptPolicy = .always
        session = URLSession(configuration: configuration)
    }

    // MARK: Request helpers

    private func makeURL(_ path: String, query: [URLQueryItem] = []) -> URL {
        var components = URLComponents(url: Self.origin.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        return components.url ?? Self.origin
    }

    private func pathSegment(_ value: String) -> String {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/?#")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    private func bearerToken() -> String? {
        if !forceBearer, CookieStore.hasAuthCookie() { return nil }
        return token?.trimmed.nilIfEmpty
    }

    private func makeRequest(
        _ path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        body: Data? = nil,
        accept: String = "application/json",
        headers: [String: String] = [:]
    ) -> URLRequest {
        var request = URLRequest(url: makeURL(path, query: query))
        request.httpMethod = method
        request.setValue(accept, forHTTPHeaderField: "Accept")
        request.setValue(TimeZone.current.identifier, forHTTPHeaderField: "x-fb-timezone")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let bearer = bearerToken() {
            request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        }
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        return request
    }

    private func sendJSON<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw APIError.from(data: data, status: status) }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError(status: status, code: "bad_response", message: "Freebuff sent an unexpected response.")
        }
    }

    // MARK: Workspace auth and models

    func workspaceAuth() async throws -> WorkspaceAuthResponse {
        try await sendJSON(makeRequest("api/workspace/auth"))
    }

    func models() async throws -> [ModelOption] {
        let catalog: ModelCatalogResponse = try await sendJSON(makeRequest("api/workspace/models"))
        return catalog.openOptions()
    }

    // MARK: Cloud history

    private func historyRequest(_ path: String, query: [URLQueryItem] = []) -> URLRequest {
        var headers: [String: String] = [:]
        if bearerToken() != nil {
            headers["x-freebuff-device-chats"] = "1"
        }
        return makeRequest("\(Self.historyPath)/\(path)", query: query, headers: headers)
    }

    private func cloudPages<T: Decodable>(_ path: String, limit: Int, maxPages: Int) async throws -> [T] {
        var all: [T] = []
        var cursor: String?
        var seen = Set<String>()
        for _ in 0..<maxPages {
            var query = [URLQueryItem(name: "limit", value: String(limit))]
            if let cursor, !cursor.isEmpty {
                query.append(URLQueryItem(name: "cursor", value: cursor))
            }
            let page: CloudHistoryPage<T> = try await sendJSON(historyRequest(path, query: query))
            all.append(contentsOf: page.items)
            guard let next = page.nextCursor?.trimmed.nilIfEmpty, seen.insert(next).inserted else { break }
            cursor = next
        }
        return all
    }

    func cloudProjects() async throws -> [CloudProject] {
        try await cloudPages("projects", limit: 50, maxPages: 20)
    }

    func cloudChats() async throws -> [CloudChatSummary] {
        try await cloudPages("chats", limit: 50, maxPages: 20)
    }

    func cloudChatsPage(limit: Int = 1) async throws -> CloudHistoryPage<CloudChatSummary> {
        try await sendJSON(historyRequest("chats", query: [URLQueryItem(name: "limit", value: String(limit))]))
    }

    func cloudChat(id: String) async throws -> CloudChatSummary {
        try await sendJSON(historyRequest("chats/\(pathSegment(id))"))
    }

    func cloudRuns(chatID: String) async throws -> [CloudRun] {
        try await cloudPages("chats/\(pathSegment(chatID))/runs", limit: 50, maxPages: 20)
    }

    func cloudEvents(runID: String) async throws -> [CloudEvent] {
        try await cloudPages("runs/\(pathSegment(runID))/events", limit: 500, maxPages: 40)
    }

    /// Returns nil on 404 (a new chat has no attachment yet).
    func cloudAttachment(chatID: String) async throws -> CloudAttachment? {
        do {
            let attachment: CloudAttachment = try await sendJSON(historyRequest("chats/\(pathSegment(chatID))/attachment"))
            return attachment
        } catch let error as APIError where error.status == 404 {
            return nil
        }
    }

    // MARK: Cloud send and run stream

    /// `POST /api/workspace/cloud/sends` with the base64 body envelope the web
    /// app uses (`{"encoding":"base64","data":"…"}` + `x-freebuff-body-encoding`).
    func cloudSend(_ payload: CloudSendBody) async throws -> CloudSendResponse {
        let json = try JSONEncoder().encode(payload)
        let envelope: [String: Any] = [
            "encoding": "base64",
            "data": json.base64EncodedString(),
        ]
        let body = try JSONSerialization.data(withJSONObject: envelope)
        var request = makeRequest(
            "api/workspace/cloud/sends",
            method: "POST",
            body: body,
            headers: [
                "x-freebuff-cloud-questions": "1",
                "x-freebuff-body-encoding": "base64",
            ]
        )
        request.timeoutInterval = 85
        return try await sendJSON(request)
    }

    /// `POST /api/workspace/cloud/runs/{id}/cancel` (`{"source":"stop"}`). Best effort.
    func cancelRun(runID: String) async {
        let body = Data("{\"source\":\"stop\"}".utf8)
        let request = makeRequest("api/workspace/cloud/runs/\(pathSegment(runID))/cancel", method: "POST", body: body)
        _ = try? await session.data(for: request)
    }

    static func isActiveStatus(_ status: String) -> Bool {
        ["queued", "running", "pending", "waiting_room", "in_progress"].contains(status.lowercased())
    }

    /// Streams one Cloud run to completion. Uses the SSE stream first and
    /// falls back to short polling (`GET /api/workspace/cloud/runs/{id}?after=`).
    func runStreamPages(runID: String, after: String = "0") -> AsyncThrowingStream<CloudStreamPage, Error> {
        let api = self
        return AsyncThrowingStream { continuation in
            let task = Task {
                var cursor = after
                var sseEnabled = true
                var emptyPolls = 0
                do {
                    while !Task.isCancelled {
                        var terminal = false
                        if sseEnabled {
                            var pagesSeen = 0
                            do {
                                let stream = try await api.ssePages(runID: runID, after: cursor)
                                for try await page in stream {
                                    if Task.isCancelled { break }
                                    if let last = page.events.last?.id, !last.isEmpty { cursor = last }
                                    pagesSeen += 1
                                    continuation.yield(page)
                                    if !WebAPI.isActiveStatus(page.status), page.events.count < 500 {
                                        terminal = true
                                        break
                                    }
                                }
                            } catch let error as APIError where [401, 403, 404].contains(error.status) {
                                throw error
                            } catch is CancellationError {
                                throw CancellationError()
                            } catch {
                                if Task.isCancelled { throw CancellationError() }
                                sseEnabled = false
                            }
                            if Task.isCancelled { break }
                            if terminal { break }
                            if pagesSeen == 0 {
                                sseEnabled = false
                            } else if sseEnabled {
                                try? await Task.sleep(nanoseconds: 250_000_000)
                            }
                        }
                        if !sseEnabled {
                            let page = try await api.pollRun(runID: runID, after: cursor)
                            if Task.isCancelled { break }
                            if let last = page.events.last?.id, !last.isEmpty { cursor = last }
                            continuation.yield(page)
                            if !WebAPI.isActiveStatus(page.status), page.events.count < 500 { break }
                            if page.events.isEmpty {
                                emptyPolls = min(emptyPolls + 1, 3)
                            } else {
                                emptyPolls = 0
                            }
                            let delayMs = page.events.count == 500 ? 0 : min(3000, 600 * (1 << emptyPolls))
                            if delayMs > 0 {
                                try await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)
                            }
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func pollRun(runID: String, after: String) async throws -> CloudStreamPage {
        var request = makeRequest(
            "api/workspace/cloud/runs/\(pathSegment(runID))",
            query: [URLQueryItem(name: "after", value: after)]
        )
        request.timeoutInterval = 30
        return try await sendJSON(request)
    }

    /// Opens `GET /api/workspace/cloud/runs/{id}/stream?after=` and yields each
    /// parsed SSE `data:` frame.
    private func ssePages(runID: String, after: String) async throws -> AsyncThrowingStream<CloudStreamPage, Error> {
        var request = makeRequest(
            "api/workspace/cloud/runs/\(pathSegment(runID))/stream",
            query: [URLQueryItem(name: "after", value: after)],
            accept: "text/event-stream"
        )
        request.timeoutInterval = 150
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError(status: 0, code: "bad_response", message: "Freebuff sent no HTTP response.")
        }
        guard http.statusCode == 200 else {
            var data = Data()
            do {
                for try await line in bytes.lines {
                    data.append(Data(line.utf8))
                    if data.count >= 65_536 { break }
                }
            } catch {
                // Ignore body read errors; the status error is what matters.
            }
            throw APIError.from(data: data, status: http.statusCode)
        }
        let contentType = (http.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
        guard contentType.contains("text/event-stream") else {
            throw APIError(status: 0, code: "stream_unavailable", message: "The live stream is not available.")
        }
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let openedAt = Date()
                    var dataLines: [String] = []
                    var bufferedBytes = 0
                    for try await rawLine in bytes.lines {
                        if Task.isCancelled { break }
                        let line = rawLine.hasSuffix("\r") ? String(rawLine.dropLast()) : rawLine
                        if line.isEmpty {
                            if !dataLines.isEmpty {
                                let payload = dataLines.joined(separator: "\n")
                                dataLines.removeAll()
                                bufferedBytes = 0
                                guard let payloadData = payload.data(using: .utf8) else { continue }
                                let page: CloudStreamPage
                                do {
                                    page = try JSONDecoder().decode(CloudStreamPage.self, from: payloadData)
                                } catch {
                                    throw APIError(status: 0, code: "bad_stream", message: "Freebuff sent an unexpected stream frame.")
                                }
                                continuation.yield(page)
                                if page.rotate == true, Date().timeIntervalSince(openedAt) >= 100 {
                                    break
                                }
                                if !WebAPI.isActiveStatus(page.status), page.events.count < 500 {
                                    break
                                }
                            }
                            continue
                        }
                        if line.hasPrefix(":") { continue }
                        if line.hasPrefix("data:") {
                            var value = String(line.dropFirst(5))
                            if value.hasPrefix(" ") { value.removeFirst() }
                            bufferedBytes += value.utf8.count
                            if bufferedBytes > 8 * 1024 * 1024 {
                                throw APIError(status: 0, code: "bad_stream", message: "Cloud stream frame too large")
                            }
                            dataLines.append(value)
                        }
                    }
                    if !dataLines.isEmpty, !Task.isCancelled {
                        let payload = dataLines.joined(separator: "\n")
                        if let payloadData = payload.data(using: .utf8),
                           let page = try? JSONDecoder().decode(CloudStreamPage.self, from: payloadData) {
                            continuation.yield(page)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    // MARK: Buffy

    func buffy(tz: String) async throws -> BuffyInfo {
        try await sendJSON(makeRequest("api/workspace/cloud/buffy", query: [URLQueryItem(name: "tz", value: tz)]))
    }

    /// Seeds Buffy's greeting run (called only when onboarding is at the
    /// greeting stage and the thread has no runs yet).
    func greetBuffy(tz: String) async throws -> BuffyInfo {
        try await sendJSON(makeRequest(
            "api/workspace/cloud/buffy/greet",
            method: "POST",
            query: [URLQueryItem(name: "tz", value: tz)],
            body: Data("{}".utf8)
        ))
    }

    // MARK: Usage

    func freebuffSession() async throws -> FreebuffSession {
        try await sendJSON(makeRequest("api/web/freebuff-session"))
    }

    func usageSummary() async throws -> UsageSummary {
        try await sendJSON(makeRequest("api/web/usage-summary"))
    }
}
