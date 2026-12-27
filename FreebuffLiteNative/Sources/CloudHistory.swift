import Foundation
import CryptoKit

/// Freebuff Cloud chat history and run events, read through the freebuff.com
/// workspace history API (`/api/workspace/cloud/history/...`). Cloud chats
/// are editable: sends go through `/api/workspace/cloud/sends` and stream from
/// `/api/workspace/cloud/runs/{id}/stream`.

// MARK: - JSON value (event payloads are open-ended)

enum JSONValue: Decodable, Equatable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported JSON value"
            )
        }
    }

    var string: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    var object: [String: JSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }

    var array: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }

    var bool: Bool? {
        if case .bool(let value) = self { return value }
        return nil
    }
}

// MARK: - Wire types

struct CloudHistoryPage<T: Decodable>: Decodable {
    let items: [T]
    let nextCursor: String?

    enum CodingKeys: String, CodingKey { case items, nextCursor }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = (try? container.decode([T].self, forKey: .items)) ?? []
        nextCursor = container.flexString(.nextCursor)
    }
}

struct CloudProject: Decodable, Equatable {
    let id: String
    let name: String
    let mode: String?

    enum CodingKeys: String, CodingKey { case id, name, mode }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.flexString(.id) ?? ""
        name = (container.flexString(.name) ?? "").trimmed
        mode = container.flexString(.mode)
    }
}

struct CloudRun: Decodable, Equatable {
    let id: String
    let chatId: String?
    let status: String
    let model: String?
    let promptPreview: String?
    let createdAt: String?
    let finishedAt: String?
    let error: String?

    enum CodingKeys: String, CodingKey {
        case id, chatId, status, model, promptPreview, createdAt, finishedAt, error
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.flexString(.id) ?? ""
        chatId = container.flexString(.chatId)
        status = (container.flexString(.status) ?? "").lowercased()
        model = container.flexString(.model)
        promptPreview = container.flexString(.promptPreview)
        createdAt = container.flexString(.createdAt)
        finishedAt = container.flexString(.finishedAt)
        error = container.flexString(.error)
    }

    var isActive: Bool {
        ["queued", "running", "pending", "waiting_room", "in_progress"].contains(status)
    }

    var startDate: Date? { CloudDates.parse(createdAt) }
    var endDate: Date? { CloudDates.parse(finishedAt) }
}

struct CloudSharer: Decodable, Equatable {
    let name: String?
    let email: String?

    enum CodingKeys: String, CodingKey { case name, email }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = container.flexString(.name)
        email = container.flexString(.email)
    }

    var displayName: String? {
        if let name = name?.trimmed, !name.isEmpty { return name }
        if let email = email?.trimmed, !email.isEmpty { return email }
        return "another account"
    }
}

struct CloudChatSummary: Decodable, Equatable {
    let id: String
    let projectId: String?
    let title: String
    let buffy: Bool
    let sharedBy: CloudSharer?
    let hasDeviceExecution: Bool
    let resourceLimited: Bool
    let archivedAt: String?
    let metadataRevision: Int64?
    let phase: String?
    let updatedAt: String?
    let lastActiveAt: String?
    let latestRun: CloudRun?
    let pinnedAt: String?
    let sideOf: String?

    enum CodingKeys: String, CodingKey {
        case id, projectId, title, buffy, sharedBy, deviceExecution, resourceLimited, archivedAt
        case metadataRevision, phase, updatedAt, lastActiveAt, latestRun, pinnedAt, sideOf
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.flexString(.id) ?? ""
        projectId = container.flexString(.projectId)
        title = container.flexString(.title) ?? ""
        buffy = (try? container.decode(Bool.self, forKey: .buffy)) ?? false
        sharedBy = try? container.decode(CloudSharer.self, forKey: .sharedBy)
        let deviceIsNull = (try? container.decodeNil(forKey: .deviceExecution)) ?? true
        hasDeviceExecution = container.contains(.deviceExecution) && !deviceIsNull
        resourceLimited = container.flexBool(.resourceLimited) ?? false
        archivedAt = container.flexString(.archivedAt)
        metadataRevision = container.flexInt64(.metadataRevision)
        phase = container.flexString(.phase)
        updatedAt = container.flexString(.updatedAt)
        lastActiveAt = container.flexString(.lastActiveAt)
        latestRun = try? container.decode(CloudRun.self, forKey: .latestRun)
        pinnedAt = container.flexString(.pinnedAt)
        sideOf = container.flexString(.sideOf)
    }
}

struct CloudEvent: Decodable, Equatable {
    let id: String
    let kind: String
    let payload: JSONValue?

    enum CodingKeys: String, CodingKey { case id, kind, payload }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.flexString(.id) ?? ""
        kind = (container.flexString(.kind) ?? "").lowercased()
        payload = try? container.decode(JSONValue.self, forKey: .payload)
    }
}

// MARK: - Dates and times

enum CloudDates {
    private static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let plain: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static let fallbacks: [DateFormatter] = {
        [
            "yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX",
            "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX",
            "yyyy-MM-dd'T'HH:mm:ssXXXXX",
        ].map { format in
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = format
            return formatter
        }
    }()

    static func parse(_ raw: String?) -> Date? {
        guard let raw = raw?.trimmed, !raw.isEmpty else { return nil }
        if let date = fractional.date(from: raw) { return date }
        if let date = plain.date(from: raw) { return date }
        for formatter in fallbacks {
            if let date = formatter.date(from: raw) { return date }
        }
        return nil
    }
}

enum TimeText {
    /// "just now", "5m ago", "3h ago", "2d ago", or a short date.
    static func relative(_ date: Date?, now: Date = Date()) -> String {
        guard let date else { return "" }
        let seconds = now.timeIntervalSince(date)
        if seconds < 45 { return "just now" }
        let minutes = Int(seconds / 60)
        if minutes < 60 { return "\(max(1, minutes))m ago" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }
        let days = hours / 24
        if days < 7 { return "\(days)d ago" }
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            formatter.dateFormat = "MMM d"
        } else {
            formatter.dateFormat = "MMM d, yyyy"
        }
        return formatter.string(from: date)
    }
}

// MARK: - Run event reducer

/// Reduces Cloud run events into one assistant turn.
///
/// Event shapes come from the web bundle's Cloud transcript reducer:
/// - `{kind: "user", payload: {prompt}}` is the user prompt.
/// - `{kind: "message", payload: {role, parts: [...]}}` are completed messages;
///   part kinds `text`, `reasoning`, `tool` (and nested `agent.blocks`) build
///   the reply. `notice` parts count as text.
/// - `{kind: "chunk", payload: "<text>"}` (or `{type: "reasoning_chunk"}` /
///   `{type: "subagent_chunk"}`) are live streamed pieces shown until the
///   matching `message` event arrives.
/// - `{kind: "event", payload: {type: "tool_call" | "text" | "reasoning" |
///   "error" | ...}}` are live tool/status events.
/// Unknown kinds are ignored.
struct CloudRunAccumulator {
    var prompt: String
    var messageText: String = ""
    var messageReasoning: String = ""
    var messageTools: [String] = []
    var streamText: String = ""
    var streamReasoning: String = ""
    var streamTools: [String] = []
    var errors: [String] = []
    var lastEventID: String = "0"

    init(prompt: String = "") {
        self.prompt = prompt
    }

    var displayText: String {
        let base = messageText.trimmed
        let live = streamText
        if base.isEmpty { return live }
        if live.trimmed.isEmpty { return base }
        let separator = messageText.hasSuffix("\n") ? "" : "\n\n"
        return messageText + separator + live
    }

    var displayReasoning: String {
        let base = messageReasoning.trimmed
        let live = streamReasoning.trimmed
        if base.isEmpty { return live }
        if live.isEmpty { return base }
        return base + "\n\n" + live
    }

    var toolNames: [String] {
        messageTools + streamTools
    }

    var firstError: String? {
        errors.last?.trimmed.nilIfEmpty
    }

    mutating func apply(_ events: [CloudEvent]) {
        for event in Self.ordered(events) {
            if !event.id.isEmpty {
                guard Self.idGreater(event.id, than: lastEventID) else { continue }
                lastEventID = event.id
            }
            consume(event)
        }
    }

    private mutating func consume(_ event: CloudEvent) {
        guard let payload = event.payload else { return }
        switch event.kind {
        case "user":
            if let object = payload.object {
                if prompt.isEmpty, let value = object["prompt"]?.string?.trimmed, !value.isEmpty {
                    prompt = value
                }
            } else if prompt.isEmpty, let value = payload.string?.trimmed, !value.isEmpty {
                prompt = value
            }
        case "message":
            guard let object = payload.object, let role = object["role"]?.string?.lowercased() else { return }
            let parts = object["parts"]?.array ?? []
            if role == "user" {
                if prompt.isEmpty {
                    var text: [String] = []
                    var ignoredReasoning: [String] = []
                    var ignoredTools: [String] = []
                    if !parts.isEmpty {
                        Self.collectMessageParts(parts, text: &text, reasoning: &ignoredReasoning, tools: &ignoredTools, depth: 0)
                    } else if let content = object["content"]?.string, !content.isEmpty {
                        text.append(content)
                    }
                    let joined = text.joined().trimmed
                    if !joined.isEmpty { prompt = joined }
                }
                return
            }
            guard role == "assistant" else { return }
            var textParts: [String] = []
            var reasoningParts: [String] = []
            var tools: [String] = []
            if !parts.isEmpty {
                Self.collectMessageParts(parts, text: &textParts, reasoning: &reasoningParts, tools: &tools, depth: 0)
            } else if let content = object["content"]?.string, !content.isEmpty {
                textParts.append(content)
            }
            let joinedText = textParts.joined()
            if !joinedText.trimmed.isEmpty {
                if !messageText.isEmpty, !messageText.hasSuffix("\n") { messageText += "\n\n" }
                messageText += joinedText
                streamText = ""
            }
            let joinedReasoning = reasoningParts.joined(separator: "\n\n").trimmed
            if !joinedReasoning.isEmpty {
                if !messageReasoning.isEmpty { messageReasoning += "\n\n" }
                messageReasoning += joinedReasoning
                streamReasoning = ""
            }
            if !tools.isEmpty {
                messageTools.append(contentsOf: tools)
                streamTools = []
            }
        case "chunk":
            switch payload {
            case .string(let piece):
                streamText += piece
            case .object(let object):
                let type = (object["type"]?.string ?? "").lowercased()
                let piece = object["chunk"]?.string ?? object["text"]?.string ?? ""
                if type.contains("reasoning") || type.contains("thinking") {
                    streamReasoning += piece
                } else if type == "subagent_chunk" || type.contains("text") || type.isEmpty {
                    streamText += piece
                }
            default:
                break
            }
        case "event":
            guard let object = payload.object else { return }
            let type = (object["type"]?.string ?? "").lowercased()
            switch type {
            case "tool_call":
                if let name = object["toolName"]?.string?.trimmed.nilIfEmpty {
                    streamTools.append(name)
                }
            case "reasoning", "reasoning_delta":
                if let piece = object["chunk"]?.string ?? object["text"]?.string {
                    streamReasoning += piece
                }
            case "text", "text_chunk", "text_delta":
                if let piece = object["text"]?.string ?? object["chunk"]?.string {
                    streamText += piece
                }
            case "error", "run_error", "failed":
                if let message = Self.payloadText(in: payload)?.trimmed.nilIfEmpty {
                    errors.append(message)
                }
            case "user_message", "user_prompt", "prompt":
                if prompt.isEmpty, let message = Self.payloadText(in: payload)?.trimmed.nilIfEmpty {
                    prompt = message
                }
            default:
                break
            }
        case "error", "run_error":
            if let message = Self.payloadText(in: payload)?.trimmed.nilIfEmpty {
                errors.append(message)
            }
        case "user_message", "prompt", "user_prompt":
            if prompt.isEmpty, let message = Self.payloadText(in: payload)?.trimmed.nilIfEmpty {
                prompt = message
            }
        default:
            break
        }
    }

    private static func collectMessageParts(
        _ parts: [JSONValue],
        text: inout [String],
        reasoning: inout [String],
        tools: inout [String],
        depth: Int
    ) {
        guard depth <= 6 else { return }
        for part in parts {
            guard let object = part.object else { continue }
            let kind = (object["kind"]?.string ?? "").lowercased()
            switch kind {
            case "text", "notice":
                if let value = object["text"]?.string, !value.isEmpty { text.append(value) }
            case "reasoning":
                if let value = object["text"]?.string, !value.isEmpty { reasoning.append(value) }
            case "tool":
                if let name = object["toolName"]?.string?.trimmed.nilIfEmpty { tools.append(name) }
            case "agent":
                if let blocks = object["blocks"]?.array {
                    collectMessageParts(blocks, text: &text, reasoning: &reasoning, tools: &tools, depth: depth + 1)
                }
            default:
                break
            }
        }
    }

    /// Event ids are decimal bigints; compare them as numbers without
    /// converting to Int64 so ids beyond 2^63 still order correctly.
    static func idGreater(_ lhs: String, than rhs: String) -> Bool {
        let left = lhs.drop(while: { $0 == "0" })
        let right = rhs.drop(while: { $0 == "0" })
        if left.count != right.count { return left.count > right.count }
        return left > right
    }

    private static func ordered(_ events: [CloudEvent]) -> [CloudEvent] {
        guard events.count > 1 else { return events }
        let numeric = events.allSatisfy { $0.id.isEmpty || $0.id.allSatisfy(\.isNumber) }
        guard numeric else { return events }
        return events.enumerated()
            .sorted { lhs, rhs in
                let left = lhs.element.id
                let right = rhs.element.id
                if left != right { return idGreater(right, than: left) }
                return lhs.offset < rhs.offset
            }
            .map { $0.element }
    }

    private static func payloadText(in value: JSONValue?) -> String? {
        guard let value else { return nil }
        switch value {
        case .string(let text):
            return text
        case .object(let object):
            for key in ["text", "content", "prompt", "message", "chunk", "error"] {
                if let field = object[key], let text = payloadText(in: field)?.trimmed, !text.isEmpty {
                    return text
                }
            }
            return nil
        case .array(let values):
            let parts = values.compactMap { payloadText(in: $0)?.trimmed }.filter { !$0.isEmpty }
            return parts.isEmpty ? nil : parts.joined(separator: "\n")
        default:
            return nil
        }
    }
}

// MARK: - Transcript builder

struct CloudTurn: Equatable {
    var userText: String
    var userDate: Date?
    var assistant: ChatMessage
}

/// Turns one Cloud run and its events into transcript messages.
enum CloudTranscript {
    static func uniqueTools(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    static func build(run: CloudRun, events: [CloudEvent]) -> CloudTurn? {
        guard !run.id.isEmpty else { return nil }
        var accumulator = CloudRunAccumulator(prompt: run.promptPreview ?? "")
        accumulator.apply(events)

        let promptText = accumulator.prompt.trimmed.isEmpty
            ? (run.promptPreview ?? "").trimmed
            : accumulator.prompt.trimmed
        let body = accumulator.displayText.trimmingCharacters(in: .whitespacesAndNewlines)
        let reasoning = accumulator.displayReasoning

        var message = ChatMessage(role: .assistant, text: body, reasoning: reasoning)
        if let model = run.model?.trimmed, !model.isEmpty {
            message.modelName = model
        }
        if let start = run.startDate, let end = run.endDate {
            message.duration = max(0, end.timeIntervalSince(start))
        }
        message.createdAt = run.endDate ?? run.startDate ?? Date()
        let tools = uniqueTools(accumulator.toolNames)
        if !tools.isEmpty {
            let shown = tools.prefix(6).joined(separator: ", ")
            let more = tools.count > 6 ? " +\(tools.count - 6) more" : ""
            message.note = "Used \(tools.count) tool\(tools.count == 1 ? "" : "s"): \(shown)\(more)"
        }

        let runError = (run.error ?? accumulator.firstError ?? "").trimmed
        if !runError.isEmpty && (body.isEmpty || run.status == "failed" || run.status == "error") {
            message.status = .failed
            message.errorText = runError
        } else if body.isEmpty {
            if run.isActive {
                message.status = .streaming
                message.text = ""
            } else if run.status == "failed" || run.status == "error" {
                message.status = .failed
                message.errorText = runError.isEmpty ? "This turn failed in Freebuff Cloud." : runError
            } else if ["cancelled", "canceled", "stopped", "interrupted"].contains(run.status) {
                message.status = .stopped
            } else {
                message.status = .done
                if message.note == nil {
                    message.text = "This turn has no text reply."
                }
            }
        } else {
            message.status = .done
            if !runError.isEmpty {
                let prefix = message.note.map { $0 + " · " } ?? ""
                message.note = prefix + "Finished with an error: \(runError)"
            }
        }

        return CloudTurn(userText: promptText, userDate: run.startDate ?? run.endDate, assistant: message)
    }
}

// MARK: - Stable ids and local cache

enum CloudIdentity {
    /// A stable UUID for a Cloud chat id, so the same chat keeps its identity
    /// across refreshes and launches.
    static func stableUUID(forCloudID cloudID: String) -> UUID {
        let digest = SHA256.hash(data: Data("freebuff-cloud-chat:\(cloudID)".utf8))
        let bytes = Array(digest.prefix(16))
        let raw: uuid_t = (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        )
        return UUID(uuid: raw)
    }
}

/// Cached Cloud chats (with loaded transcripts) plus the model catalog and
/// account snapshot in Application Support, so the app opens with real content.
enum CloudCacheStore {
    private static func directoryURL() -> URL? {
        let fileManager = FileManager.default
        guard let base = try? fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else {
            return nil
        }
        let directory = base.appendingPathComponent("FreebuffLiteNative", isDirectory: true)
        if !fileManager.fileExists(atPath: directory.path) {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory
    }

    private static func fileURL() -> URL? {
        directoryURL()?.appendingPathComponent("cloud-chats.json")
    }

    static func load() -> [Chat] {
        guard let url = fileURL(), let data = try? Data(contentsOf: url) else { return [] }
        let decoded = (try? JSONDecoder().decode([Chat].self, from: data)) ?? []
        return decoded.filter { $0.isCloud }
    }

    static func save(_ chats: [Chat]) {
        guard let url = fileURL() else { return }
        let cloud = chats.filter { $0.isCloud }
        guard let data = try? JSONEncoder().encode(cloud) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func cachedChatCount() -> Int {
        load().filter { !$0.messages.isEmpty }.count
    }

    /// Total bytes of the app's local cache files.
    static func cacheBytes() -> Int64 {
        guard let directory = directoryURL() else { return 0 }
        let names = ["cloud-chats.json", "models.json"]
        var total: Int64 = 0
        for name in names {
            let url = directory.appendingPathComponent(name)
            if let values = try? url.resourceValues(forKeys: [.fileSizeKey]), let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    static func clearChats() {
        guard let url = fileURL() else { return }
        try? FileManager.default.removeItem(at: url)
    }

    static func clearModels() {
        guard let url = directoryURL()?.appendingPathComponent("models.json") else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// Model catalog cache (last server list).
enum ModelCatalogCache {
    private static func fileURL() -> URL? {
        guard let base = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else {
            return nil
        }
        let directory = base.appendingPathComponent("FreebuffLiteNative", isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory.appendingPathComponent("models.json")
    }

    static func load() -> [ModelOption] {
        guard let url = fileURL(), let data = try? Data(contentsOf: url) else { return [] }
        let decoded = (try? JSONDecoder().decode([ModelOption].self, from: data)) ?? []
        return decoded.filter { $0.isOpen && !$0.key.isEmpty }
    }

    static func save(_ models: [ModelOption]) {
        guard let url = fileURL(), let data = try? JSONEncoder().encode(models) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
