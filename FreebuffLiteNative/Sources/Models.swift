import Foundation

// MARK: - Chat modes and models

/// The three sections of the Freebuff Lite sidebar. Every mode uses the same
/// free-mode completion endpoint; the mode selects the system prompt.
enum ChatMode: String, Codable, CaseIterable, Identifiable {
    case buffy
    case code
    case chat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .buffy: return "Buffy"
        case .code: return "Code"
        case .chat: return "Chat"
        }
    }

    var emptyTitle: String {
        switch self {
        case .buffy: return "Hey, I'm Buffy"
        case .code: return "What can I help build?"
        case .chat: return "Ask me anything"
        }
    }

    var emptySubtitle: String {
        switch self {
        case .buffy: return "Your free assistant. Ask a question or start a task."
        case .code: return "Ask for code, a fix, or an explanation."
        case .chat: return "Questions, writing, and ideas. No project needed."
        }
    }

    /// The system prompt starts with the public Freebuff root opening
    /// ("You are Buffy, the coding agent behind Freebuff."). Freebuff's free
    /// mode accepts requests only when the system message starts with it.
    var systemPrompt: String {
        let opening = "You are Buffy, the coding agent behind Freebuff."
        let tail = """
        You are talking to the user in Freebuff Lite, a small native iOS chat app. You have no tools in this app: you cannot run commands, read or write files, browse the web, or change anything outside this conversation. When a task needs tools, say so plainly and answer what you can from the conversation.

        Format your reply as Markdown. Use short paragraphs, lists, and fenced code blocks with a language tag. Be honest and do not invent facts, links, or results.
        """
        switch self {
        case .buffy:
            return opening + "\n\nIn this app you are in Buffy mode, the user's personal assistant. Help with everyday questions, planning, writing, and ideas.\n\n" + tail
        case .code:
            return opening + "\n\nIn this app you are in Code mode. Help the user write, explain, review, and fix code.\n\n" + tail
        case .chat:
            return opening + "\n\nIn this app you are in Chat mode. Answer questions clearly and conversationally.\n\n" + tail
        }
    }
}

/// A free-mode model from Freebuff's public free-agent list
/// (`common/src/constants/free-agents.ts`).
///
/// `agentID` is the base3 CLI root the CLI runs for this model in fallback
/// mode (`CLI_HARNESS = 'base3'`, `FREEBUFF_CLI_BASE3_AGENT_ID_BY_MODEL`).
/// The CLI starts a run under that root (`POST /api/v1/agent-runs`) before it
/// calls `/api/v1/chat/completions` with the returned run id.
struct ModelOption: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let tagline: String
    let agentID: String

    static let all: [ModelOption] = [
        ModelOption(id: "deepseek/deepseek-v4-flash", name: "DeepSeek V4 Flash", tagline: "Fast free model. The default.", agentID: "base3-free-deepseek-flash"),
        ModelOption(id: "mimo/mimo-v2.5", name: "MiMo 2.5", tagline: "Small free model.", agentID: "base3-free-mimo"),
        ModelOption(id: "z-ai/glm-5.3-flash", name: "GLM 5.3 Flash", tagline: "Free model.", agentID: "base3-free-glm-5-3-flash"),
        ModelOption(id: "openai/gpt-6-luna", name: "GPT-6 Luna", tagline: "Free model from OpenAI.", agentID: "base3-free-luna-6"),
    ]

    static let defaultID = "deepseek/deepseek-v4-flash"

    static func byID(_ id: String) -> ModelOption {
        if let match = all.first(where: { $0.id == id || $0.agentID == id }) { return match }
        return ModelOption(id: id, name: id, tagline: "Free model.", agentID: "")
    }

    /// A readable name for a model id or agent id, for Cloud chat rows.
    static func displayName(for raw: String?) -> String? {
        guard let raw = raw?.trimmed, !raw.isEmpty else { return nil }
        if let match = all.first(where: { $0.id == raw || $0.agentID == raw }) {
            return match.name
        }
        return raw
    }
}

// MARK: - Local and Cloud chat storage

struct Chat: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var mode: ChatMode
    var title: String = ""
    var modelID: String = ModelOption.defaultID
    var messages: [ChatMessage] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    // Freebuff Cloud history (read-only). Nil for chats stored on this device.
    var cloudID: String? = nil
    var cloudProjectID: String? = nil
    var projectName: String? = nil
    var cloudSharedBy: String? = nil
    var cloudHasDeviceExecution: Bool = false
    var cloudUpdatedAt: Date? = nil
    var isPinned: Bool = false

    var isCloud: Bool { cloudID != nil }

    init(
        id: UUID = UUID(),
        mode: ChatMode,
        title: String = "",
        modelID: String = ModelOption.defaultID,
        messages: [ChatMessage] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.mode = mode
        self.title = title
        self.modelID = modelID
        self.messages = messages
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

struct ChatMessage: Identifiable, Codable, Equatable {
    enum Role: String, Codable {
        case user
        case assistant
    }

    enum Status: String, Codable {
        case done
        case streaming
        case failed
        case stopped
    }

    var id: UUID = UUID()
    var role: Role
    var text: String = ""
    var reasoning: String = ""
    var status: Status = .done
    var errorText: String? = nil
    var modelName: String? = nil
    var duration: Double? = nil
    var createdAt: Date = Date()
    /// A short factual note, e.g. "Used 2 tools: read_files, str_replace".
    var note: String? = nil
}

/// One message in the OpenAI-compatible completion request body.
struct WireMessage: Encodable {
    let role: String
    let content: String
}

// MARK: - Account

/// The signed-in user and bearer token. Stored as JSON in the Keychain.
struct LoginUser: Codable, Equatable {
    var id: String
    var name: String?
    var email: String?
    var authToken: String

    enum CodingKeys: String, CodingKey {
        case id, name, email, authToken
    }

    init(id: String, name: String?, email: String?, authToken: String) {
        self.id = id
        self.name = name
        self.email = email
        self.authToken = authToken
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.flexString(.id) ?? ""
        name = container.flexString(.name)
        email = container.flexString(.email)
        authToken = container.flexString(.authToken) ?? ""
    }

    var displayName: String {
        if let name = name?.trimmed, !name.isEmpty { return name }
        if let email = email, !email.isEmpty {
            return String(email.split(separator: "@").first ?? "Freebuff user")
        }
        return "Freebuff user"
    }

    var initial: String {
        String(displayName.prefix(1)).uppercased()
    }
}

struct LoginCode: Decodable {
    let fingerprintId: String
    let fingerprintHash: String
    let loginUrl: String
    let expiresAt: String
    let expiresInMs: Int64

    enum CodingKeys: String, CodingKey {
        case fingerprintId, fingerprintHash, loginUrl, expiresAt, expiresInMs
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        fingerprintId = container.flexString(.fingerprintId) ?? ""
        fingerprintHash = container.flexString(.fingerprintHash) ?? ""
        loginUrl = container.flexString(.loginUrl) ?? ""
        expiresAt = container.flexString(.expiresAt) ?? ""
        expiresInMs = container.flexInt64(.expiresInMs) ?? 3_600_000
    }
}

struct LoginSheetItem: Identifiable {
    let id = UUID()
    let url: URL
}

/// Response of `/api/v1/freebuff/session`, `/api/v1/freebuff/session/admission`
/// and `/api/v1/freebuff/session/attempt`.
struct FreeSession: Decodable {
    let status: String
    let model: String?
    let instanceId: String?
    let expiresAt: String?
    let remainingMs: Double?
    let message: String?
    let error: String?
    let retryAfterMs: Double?
    let currentModel: String?
    let requestedModel: String?
    let currentInstanceId: String?

    enum CodingKeys: String, CodingKey {
        case status, model, instanceId, expiresAt, remainingMs, message, error, retryAfterMs
        case currentModel, requestedModel, currentInstanceId
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        status = container.flexString(.status) ?? "none"
        model = container.flexString(.model)
        instanceId = container.flexString(.instanceId)
        expiresAt = container.flexString(.expiresAt)
        remainingMs = container.flexDouble(.remainingMs)
        message = container.flexString(.message)
        error = container.flexString(.error)
        retryAfterMs = container.flexDouble(.retryAfterMs)
        currentModel = container.flexString(.currentModel)
        requestedModel = container.flexString(.requestedModel)
        currentInstanceId = container.flexString(.currentInstanceId)
    }

    init(status: String) {
        self.status = status
        self.model = nil
        self.instanceId = nil
        self.expiresAt = nil
        self.remainingMs = nil
        self.message = nil
        self.error = nil
        self.retryAfterMs = nil
        self.currentModel = nil
        self.requestedModel = nil
        self.currentInstanceId = nil
    }

    /// When the active session ends. Uses `remainingMs` when present so a
    /// wrong device clock cannot shorten or extend the session; otherwise
    /// reads the server's `expiresAt`.
    var expiryDate: Date {
        if let remainingMs, remainingMs > 0 {
            return Date().addingTimeInterval(remainingMs / 1000.0)
        }
        if let parsed = CloudDates.parse(expiresAt) {
            return parsed
        }
        return Date().addingTimeInterval(3600)
    }
}

// MARK: - Decoding helpers

extension KeyedDecodingContainer {
    /// Reads a value that Freebuff sends as a string or a number.
    func flexString(_ key: Key) -> String? {
        if let value = try? decode(String.self, forKey: key) { return value }
        if let value = try? decode(Int64.self, forKey: key) { return String(value) }
        if let value = try? decode(Double.self, forKey: key) { return String(value) }
        return nil
    }

    func flexInt64(_ key: Key) -> Int64? {
        if let value = try? decode(Int64.self, forKey: key) { return value }
        if let value = try? decode(Double.self, forKey: key) { return Int64(value) }
        if let value = try? decode(String.self, forKey: key) { return Int64(value) }
        return nil
    }

    func flexDouble(_ key: Key) -> Double? {
        if let value = try? decode(Double.self, forKey: key) { return value }
        if let value = try? decode(Int64.self, forKey: key) { return Double(value) }
        if let value = try? decode(String.self, forKey: key) { return Double(value) }
        return nil
    }
}

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
