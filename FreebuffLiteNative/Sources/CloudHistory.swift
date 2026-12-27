import Foundation
import CryptoKit

/// Freebuff Cloud chat history, read from the public Cloud history API
/// (`common/src/desktop-cloud/history.ts`). Cloud chats open read-only in
/// this app; new chats use the free-mode completion flow below.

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
    let archivedAt: String?
    let metadataRevision: Int64?
    let phase: String?
    let updatedAt: String?
    let lastActiveAt: String?
    let latestRun: CloudRun?
    let pinnedAt: String?
    let sideOf: String?

    enum CodingKeys: String, CodingKey {
        case id, projectId, title, buffy, sharedBy, deviceExecution, archivedAt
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

// MARK: - Transcript builder

struct CloudTurn: Equatable {
    var userText: String
    var userDate: Date?
    var assistant: ChatMessage
}

/// Turns one Cloud run and its events into transcript messages.
///
/// Event shapes come from the public source (`common/src/desktop-cloud/run-stream.ts`,
/// `common/src/ads/agentic-ad-lab-trace.ts` and its tests):
/// - `{kind: "chunk", payload: "<text>"}` is model text.
/// - `{kind: "chunk", payload: {type: "reasoning_chunk", chunk: "..."}}` is reasoning.
/// - `{kind: "event", payload: {type: "tool_call", toolName, input}}` is a tool call.
/// - `{kind: "event", payload: {type: "tool_result", toolName, output}}` is its result.
/// Unknown kinds are ignored.
enum CloudTranscript {
    static func build(run: CloudRun, events: [CloudEvent]) -> CloudTurn? {
        guard !run.id.isEmpty else { return nil }
        var text = ""
        var reasoning = ""
        var toolNames: [String] = []
        var errors: [String] = []
        var explicitPrompt: String?

        for event in ordered(events) {
            switch event.kind {
            case "chunk":
                guard let payload = event.payload else { continue }
                switch payload {
                case .string(let piece):
                    text += piece
                case .object(let object):
                    let type = (object["type"]?.string ?? "").lowercased()
                    let piece = object["chunk"]?.string
                        ?? object["text"]?.string
                        ?? object["content"]?.string
                        ?? ""
                    if type.contains("reasoning") || type.contains("thinking") {
                        reasoning += piece
                    } else if type == "text" || type == "text_chunk" || type == "text_delta" {
                        text += piece
                    }
                default:
                    break
                }
            case "event":
                guard let object = event.payload?.object else { continue }
                let type = (object["type"]?.string ?? "").lowercased()
                switch type {
                case "tool_call":
                    if let name = object["toolName"]?.string?.trimmed, !name.isEmpty {
                        toolNames.append(name)
                    }
                case "tool_result":
                    if let failure = object["error"]?.string?.trimmed, !failure.isEmpty {
                        errors.append(failure)
                    }
                case "reasoning", "reasoning_delta":
                    if let piece = object["chunk"]?.string ?? object["text"]?.string {
                        reasoning += piece
                    }
                case "error", "run_error", "failed":
                    if let message = payloadText(in: event.payload), !message.isEmpty {
                        errors.append(message)
                    }
                case "user_message", "user_prompt", "prompt":
                    if let message = payloadText(in: event.payload), !message.isEmpty {
                        explicitPrompt = message
                    }
                default:
                    break
                }
            case "error", "run_error":
                if let message = payloadText(in: event.payload), !message.isEmpty {
                    errors.append(message)
                }
            case "reasoning", "reasoning_chunk":
                if let piece = payloadText(in: event.payload), !piece.isEmpty {
                    reasoning += piece
                }
            case "user_message", "prompt", "user_prompt":
                if let message = payloadText(in: event.payload), !message.isEmpty {
                    explicitPrompt = message
                }
            default:
                break
            }
        }

        let promptText = (explicitPrompt ?? run.promptPreview ?? "").trimmed
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var message = ChatMessage(role: .assistant, text: body, reasoning: reasoning)
        if let model = run.model?.trimmed, !model.isEmpty {
            message.modelName = model
        }
        if let start = run.startDate, let end = run.endDate {
            message.duration = max(0, end.timeIntervalSince(start))
        }
        message.createdAt = run.endDate ?? run.startDate ?? Date()
        if !toolNames.isEmpty {
            var seen = Set<String>()
            let unique = toolNames.filter { seen.insert($0).inserted }
            let shown = unique.prefix(6).joined(separator: ", ")
            let more = unique.count > 6 ? " +\(unique.count - 6) more" : ""
            message.note = "Used \(unique.count) tool\(unique.count == 1 ? "" : "s"): \(shown)\(more)"
        }

        let runError = (run.error ?? errors.last ?? "").trimmed
        if !runError.isEmpty && (body.isEmpty || run.status == "failed" || run.status == "error") {
            message.status = .failed
            message.errorText = runError
        } else if body.isEmpty {
            if run.isActive {
                message.status = .done
                message.text = "Still running in Freebuff Cloud. Open freebuff.com to see the live turn."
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
        }

        return CloudTurn(userText: promptText, userDate: run.startDate ?? run.endDate, assistant: message)
    }

    /// Event ids are decimal bigints and events come oldest first. Sort by id
    /// when every id is numeric so the transcript is always in order.
    private static func ordered(_ events: [CloudEvent]) -> [CloudEvent] {
        guard events.count > 1, events.allSatisfy({ Int64($0.id) != nil }) else { return events }
        return events.enumerated()
            .sorted { lhs, rhs in
                let left = Int64(lhs.element.id) ?? 0
                let right = Int64(rhs.element.id) ?? 0
                if left != right { return left < right }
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
            for key in ["text", "content", "prompt", "message", "chunk", "input", "error"] {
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

/// Cached Cloud chats (with loaded transcripts) in Application Support, so
/// the chat list and opened chats show right away after a relaunch.
enum CloudCacheStore {
    private static func fileURL() -> URL? {
        let fileManager = FileManager.default
        guard let base = try? fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else {
            return nil
        }
        let directory = base.appendingPathComponent("FreebuffLiteNative", isDirectory: true)
        if !fileManager.fileExists(atPath: directory.path) {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory.appendingPathComponent("cloud-chats.json")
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
}
