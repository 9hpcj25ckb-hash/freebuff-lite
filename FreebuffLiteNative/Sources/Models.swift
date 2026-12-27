import Foundation

// MARK: - Chat modes and models

/// The three sections of the Freebuff Lite sidebar: Buffy (the real
/// freebuff.com Buffy thread), Code and Chat (cloud chats).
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
        case .buffy: return "Your free assistant from freebuff.com. Ask a question or start a task."
        case .code: return "Ask for code, a fix, or an explanation."
        case .chat: return "Questions, writing, and ideas. No project needed."
        }
    }
}

/// A model from freebuff.com's workspace catalog (`GET /api/workspace/models`).
///
/// `key` is the picker key (catalog rows use `m-…` keys). `wire` is the model
/// handle sent to the cloud send API. `catalog` is true when `key` is a
/// `m-` catalog key, which tells the admission to use the catalog entry.
struct ModelOption: Identifiable, Equatable, Hashable, Codable {
    let key: String
    let wire: String
    let name: String
    let tagline: String
    let catalog: Bool
    let premium: Bool
    let isOpen: Bool

    var id: String { key }

    /// Catalog keys look like `m-0123456789` (m- plus 10 lowercase hex chars).
    static func isCatalogKey(_ value: String) -> Bool {
        guard value.hasPrefix("m-"), value.count == 12 else { return false }
        let hex = value.dropFirst(2)
        return hex.allSatisfy { ("0"..."9").contains($0) || ("a"..."f").contains($0) }
    }

    static let defaultID = "deepseek/deepseek-v4-flash"

    /// Built-in models from the official web bundle. Used only when the server
    /// catalog cannot be loaded yet; the server list is always preferred.
    static let fallback: [ModelOption] = [
        ModelOption(key: "deepseek/deepseek-v4-flash", wire: "deepseek/deepseek-v4-flash", name: "DeepSeek V4.1 Flash", tagline: "Smart & fast. The default.", catalog: false, premium: false, isOpen: true),
        ModelOption(key: "deepseek/deepseek-v4-flash-fast", wire: "deepseek/deepseek-v4-flash-fast", name: "DeepSeek V4.1 Flash Fast", tagline: "Fastest replies.", catalog: false, premium: false, isOpen: true),
        ModelOption(key: "z-ai/glm-5.3-flash", wire: "z-ai/glm-5.3-flash", name: "GLM 5.3 Flash", tagline: "Deep reasoning.", catalog: false, premium: false, isOpen: true),
        ModelOption(key: "openai/gpt-6-luna", wire: "openai/gpt-6-luna", name: "GPT-6 Luna", tagline: "Strong all-around.", catalog: false, premium: false, isOpen: true),
        ModelOption(key: "openai/gpt-6.1-sol", wire: "openai/gpt-6.1-sol", name: "GPT-6.1 Sol", tagline: "Agentic workhorse.", catalog: false, premium: true, isOpen: true),
        ModelOption(key: "openai/gpt-6.1-terra", wire: "openai/gpt-6.1-terra", name: "GPT-6.1 Terra", tagline: "Long-running tasks.", catalog: false, premium: true, isOpen: true),
        ModelOption(key: "google/gemini-3.8-flash", wire: "google/gemini-3.8-flash", name: "Gemini 3.8 Flash", tagline: "Fast with 1M context.", catalog: false, premium: true, isOpen: true),
        ModelOption(key: "google/gemini-4-argon", wire: "google/gemini-4-argon", name: "Gemini 4 Argon", tagline: "Large context.", catalog: false, premium: true, isOpen: true),
        ModelOption(key: "mimo/mimo-v2.6-pro", wire: "mimo/mimo-v2.6-pro", name: "MiMo 2.6 Pro", tagline: "Free model.", catalog: false, premium: true, isOpen: true),
        ModelOption(key: "mimo/mimo-v2.5", wire: "mimo/mimo-v2.5", name: "MiMo v2.6 Flash Fast", tagline: "Fast free model.", catalog: false, premium: false, isOpen: true),
        ModelOption(key: "minimax/minimax-m3", wire: "minimax/minimax-m3", name: "MiniMax M3", tagline: "Free model.", catalog: false, premium: true, isOpen: true),
        ModelOption(key: "deepseek/deepseek-v4-pro", wire: "deepseek/deepseek-v4-pro", name: "DeepSeek V4 Pro", tagline: "Deeper reasoning.", catalog: false, premium: true, isOpen: true),
        ModelOption(key: "anthropic/claude-fable-5.1", wire: "anthropic/claude-fable-5.1", name: "Claude Fable 5.1", tagline: "Most capable.", catalog: false, premium: true, isOpen: true),
        ModelOption(key: "z-ai/glm-5.2", wire: "z-ai/glm-5.2", name: "GLM 5.2", tagline: "Unlock by referring friends.", catalog: false, premium: true, isOpen: true),
    ]

    /// Display names from the official web bundle, so history rows can show a
    /// readable name even when the model is no longer offered.
    static let knownNames: [String: String] = [
        "deepseek/deepseek-v4-flash": "DeepSeek V4.1 Flash",
        "deepseek/deepseek-v4-flash-fast": "DeepSeek V4.1 Flash Fast",
        "deepseek/deepseek-v4-pro": "DeepSeek V4 Pro",
        "z-ai/glm-5.3-flash": "GLM 5.3 Flash",
        "z-ai/glm-5.2": "GLM 5.2",
        "minimax/minimax-m3": "MiniMax M3",
        "openai/gpt-6-luna": "GPT-6 Luna",
        "openai/gpt-6.1-sol": "GPT-6.1 Sol",
        "openai/gpt-6.1-terra": "GPT-6.1 Terra",
        "openai/gpt-5.6-luna": "GPT-5.6 Luna",
        "google/gemini-3.8-flash": "Gemini 3.8 Flash",
        "google/gemini-4-argon": "Gemini 4 Argon",
        "mimo/mimo-v2.5": "MiMo v2.6 Flash Fast",
        "mimo/mimo-v2.6-pro": "MiMo 2.6 Pro",
        "mimo/mimo-v2.6-flash": "MiMo v2.6 Flash",
        "anthropic/claude-fable-5.1": "Claude Fable 5.1",
        "meta/muse-spark-1.2-contributor": "Muse Spark 1.2",
        "meta/muse-spark-1.3-contributor": "Muse Spark 1.3",
        "stealth/ox-alpha": "Ox Alpha",
        "stealth/space-bunny-alpha": "Space Bunny Alpha",
        "crof/kimi-k3-eco": "Kimi K3",
        "moonshotai/kimi-k3": "Kimi K3",
    ]

    /// Finds the option for a model key, handle, or dated handle.
    static func resolve(_ raw: String?, in options: [ModelOption]) -> ModelOption? {
        guard let raw = raw?.trimmed, !raw.isEmpty else { return nil }
        if let exact = options.first(where: { $0.key == raw || $0.wire == raw }) { return exact }
        let lower = raw.lowercased()
        if let folded = options.first(where: { $0.key.lowercased() == lower || $0.wire.lowercased() == lower }) {
            return folded
        }
        if let dated = options.first(where: { option in
            [option.key, option.wire].contains { candidate in
                guard raw.hasPrefix(candidate + "-") else { return false }
                let rest = raw.dropFirst(candidate.count + 1)
                return rest.first?.isNumber == true
            }
        }) {
            return dated
        }
        return nil
    }

    static func byID(_ id: String) -> ModelOption {
        if let match = resolve(id, in: fallback) { return match }
        if let name = knownNames[id] {
            return ModelOption(key: id, wire: id, name: name, tagline: "", catalog: isCatalogKey(id), premium: false, isOpen: true)
        }
        return ModelOption(key: id, wire: id, name: id, tagline: "", catalog: isCatalogKey(id), premium: false, isOpen: true)
    }

    /// A readable name for a model key, handle, or dated handle (for history rows).
    static func displayName(for raw: String?) -> String? {
        guard let raw = raw?.trimmed, !raw.isEmpty else { return nil }
        if let match = resolve(raw, in: fallback) { return match.name }
        if let name = knownNames[raw] { return name }
        let lower = raw.lowercased()
        for (key, name) in knownNames where lower.hasPrefix(key.lowercased() + "-") {
            return name
        }
        let tail = raw.split(separator: "/").last.map(String.init) ?? raw
        return tail.isEmpty ? raw : tail
    }
}

// MARK: - Chat storage

struct Chat: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var mode: ChatMode
    var title: String = ""
    var modelID: String = ModelOption.defaultID
    var messages: [ChatMessage] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    /// Freebuff Cloud chat id (workspace id). Nil only for a brand-new chat
    /// whose first message has not been sent yet.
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

// MARK: - Account

/// The signed-in user. Stored as JSON in the Keychain together with the web
/// session cookies (`CookieStore`). `authToken` holds the optional CLI browser
/// code token for the bearer fallback; it is empty for web-cookie sign-ins.
struct LoginUser: Codable, Equatable {
    var id: String
    var name: String?
    var email: String?
    var authToken: String

    enum CodingKeys: String, CodingKey {
        case id, name, email, authToken
    }

    init(id: String, name: String?, email: String?, authToken: String = "") {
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

    func flexBool(_ key: Key) -> Bool? {
        if let value = try? decode(Bool.self, forKey: key) { return value }
        if let value = flexInt64(key) { return value != 0 }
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
