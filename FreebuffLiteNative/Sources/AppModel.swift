import Foundation
import SwiftUI

/// App state: sign-in, local chats, and one active reply stream at a time.
@MainActor
final class AppModel: ObservableObject {
    @Published var user: LoginUser?
    @Published private(set) var chats: [Chat] = []
    @Published var currentChatID: UUID?
    @Published var selectedMode: ChatMode = .code
    @Published var defaultModelID: String
    @Published var isStreaming: Bool = false
    @Published private(set) var streamingChatID: UUID?

    // Login state
    @Published var loginError: String?
    @Published private(set) var isLoginPending: Bool = false
    @Published var loginSheet: LoginSheetItem?
    @Published var statusNotice: String?

    private let api = FreebuffAPI()
    private let installID: String
    private let clientID: String

    private struct ActiveSession {
        let model: String
        let expiresAt: Date
    }

    private struct PendingLogin {
        let fingerprintId: String
        let fingerprintHash: String
        let expiresAtRaw: String
        let expiresAt: Date
        let loginUrl: URL
    }

    private var activeSession: ActiveSession?
    private var streamingTask: Task<Void, Never>?
    private var loginPollTask: Task<Void, Never>?
    private var pendingLogin: PendingLogin?

    private var streamText = ""
    private var streamReasoning = ""
    private var lastFlushAt = Date.distantPast
    private var streamStartedAt = Date()

    // MARK: Init

    init() {
        let defaults = UserDefaults.standard
        if let saved = defaults.string(forKey: "installID"), !saved.isEmpty {
            installID = saved
        } else {
            let value = UUID().uuidString.lowercased()
            defaults.set(value, forKey: "installID")
            installID = value
        }
        if let saved = defaults.string(forKey: "clientID"), !saved.isEmpty {
            clientID = saved
        } else {
            let value = UUID().uuidString.lowercased()
            defaults.set(value, forKey: "clientID")
            clientID = value
        }
        defaultModelID = defaults.string(forKey: "defaultModelID") ?? ModelOption.defaultID

        var loaded = ChatPersistence.load()
        for chatIndex in loaded.indices {
            for messageIndex in loaded[chatIndex].messages.indices where loaded[chatIndex].messages[messageIndex].status == .streaming {
                loaded[chatIndex].messages[messageIndex].status = .stopped
            }
        }
        chats = loaded

        if let savedUser = KeychainStore.load(), !savedUser.authToken.isEmpty {
            user = savedUser
            if let latest = loaded.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
                currentChatID = latest.id
                selectedMode = latest.mode
            }
            Task { await validateSavedToken() }
        }
    }

    // MARK: Account validation

    private func validateSavedToken() async {
        guard let token = user?.authToken else { return }
        do {
            let fresh = try await api.me(token: token)
            guard var current = user, current.authToken == token else { return }
            if let id = fresh.id?.nilIfEmpty { current.id = id }
            if let email = fresh.email?.nilIfEmpty { current.email = email }
            if let name = fresh.name?.nilIfEmpty { current.name = name }
            user = current
            KeychainStore.save(current)
        } catch let error as APIError where error.status == 401 {
            signOut(reason: "Your sign-in expired. Please sign in again.")
        } catch {
            // No network: keep the saved sign-in and try again on the next send.
        }
    }

    // MARK: Login

    func beginLogin() {
        guard !isLoginPending else { return }
        loginError = nil
        statusNotice = nil
        isLoginPending = true
        let fingerprintId = "freebuff-lite-ios-" + UUID().uuidString.lowercased()
        Task {
            do {
                let code = try await api.requestLoginCode(fingerprintId: fingerprintId)
                guard let url = URL(string: code.loginUrl) else {
                    throw APIError(status: 200, code: "bad_response", message: "Freebuff sent an invalid sign-in link.")
                }
                let expiresInSeconds = Double(code.expiresInMs) / 1000.0
                let pending = PendingLogin(
                    fingerprintId: code.fingerprintId.isEmpty ? fingerprintId : code.fingerprintId,
                    fingerprintHash: code.fingerprintHash,
                    expiresAtRaw: code.expiresAt,
                    expiresAt: Date().addingTimeInterval(expiresInSeconds > 0 ? expiresInSeconds : 3600),
                    loginUrl: url
                )
                pendingLogin = pending
                loginSheet = LoginSheetItem(url: url)
                startLoginPolling()
            } catch {
                isLoginPending = false
                loginError = errorText(error)
            }
        }
    }

    func reopenLoginPage() {
        guard let pending = pendingLogin, Date() < pending.expiresAt.addingTimeInterval(-5) else {
            cancelPendingLogin()
            beginLogin()
            return
        }
        loginSheet = LoginSheetItem(url: pending.loginUrl)
    }

    func cancelPendingLogin() {
        loginPollTask?.cancel()
        loginPollTask = nil
        pendingLogin = nil
        isLoginPending = false
        loginSheet = nil
    }

    func loginSheetDismissed() {
        guard user == nil else { return }
        cancelPendingLogin()
    }

    private func startLoginPolling() {
        loginPollTask?.cancel()
        loginPollTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                guard let pending = self.pendingLogin else { return }
                if Date() >= pending.expiresAt.addingTimeInterval(-5) {
                    self.failPendingLogin("The sign-in code expired. Tap Continue in browser to get a new one.")
                    return
                }
                do {
                    let result = try await self.api.pollLogin(
                        fingerprintId: pending.fingerprintId,
                        fingerprintHash: pending.fingerprintHash,
                        expiresAt: pending.expiresAtRaw
                    )
                    if case .approved(let loggedIn) = result {
                        self.finishLogin(loggedIn)
                        return
                    }
                } catch let error as APIError where [400, 404, 410].contains(error.status) {
                    self.failPendingLogin("The sign-in code expired. Tap Continue in browser to get a new one.")
                    return
                } catch {
                    // Network hiccup: keep polling until the code expires.
                }
                try? await Task.sleep(nanoseconds: 2_500_000_000)
            }
        }
    }

    private func failPendingLogin(_ message: String) {
        loginPollTask = nil
        pendingLogin = nil
        loginSheet = nil
        isLoginPending = false
        loginError = message
    }

    private func finishLogin(_ loggedIn: LoginUser) {
        loginPollTask?.cancel()
        loginPollTask = nil
        pendingLogin = nil
        loginSheet = nil
        isLoginPending = false
        loginError = nil
        statusNotice = nil
        var account = loggedIn
        if account.id.isEmpty { account.id = "me" }
        user = account
        KeychainStore.save(account)
        activeSession = nil
        if currentChatID == nil, let latest = chats.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
            currentChatID = latest.id
            selectedMode = latest.mode
        }
    }

    func signOut(reason: String? = nil) {
        streamingTask?.cancel()
        streamingTask = nil
        loginPollTask?.cancel()
        loginPollTask = nil
        pendingLogin = nil
        loginSheet = nil
        isLoginPending = false
        isStreaming = false
        streamingChatID = nil
        streamText = ""
        streamReasoning = ""
        activeSession = nil
        user = nil
        currentChatID = nil
        chats = []
        ChatPersistence.save([])
        KeychainStore.clear()
        loginError = nil
        loginSheet = nil
        statusNotice = reason
    }

    // MARK: Chats

    var currentChat: Chat? {
        guard let id = currentChatID else { return nil }
        return chats.first(where: { $0.id == id })
    }

    var activeModel: ModelOption {
        if let chat = currentChat, !chat.modelID.isEmpty {
            return ModelOption.byID(chat.modelID)
        }
        return ModelOption.byID(defaultModelID)
    }

    func chats(in mode: ChatMode) -> [Chat] {
        chats.filter { $0.mode == mode }.sorted { $0.updatedAt > $1.updatedAt }
    }

    func select(chat: Chat) {
        currentChatID = chat.id
        selectedMode = chat.mode
    }

    func openBuffy() {
        selectedMode = .buffy
        if let latest = chats(in: .buffy).first {
            currentChatID = latest.id
        } else {
            newChat(mode: .buffy)
        }
    }

    func newChat(mode: ChatMode) {
        selectedMode = mode
        if let empty = chats.first(where: { $0.mode == mode && $0.messages.isEmpty }) {
            currentChatID = empty.id
            return
        }
        let chat = Chat(mode: mode, modelID: defaultModelID)
        chats.insert(chat, at: 0)
        currentChatID = chat.id
        persist()
    }

    func delete(chatID: UUID) {
        if streamingChatID == chatID { stop() }
        chats.removeAll { $0.id == chatID }
        if currentChatID == chatID { currentChatID = nil }
        persist()
    }

    func selectModel(_ id: String) {
        defaultModelID = id
        UserDefaults.standard.set(id, forKey: "defaultModelID")
        if let index = chats.firstIndex(where: { $0.id == currentChatID }), chats[index].messages.isEmpty {
            chats[index].modelID = id
            persist()
        }
    }

    // MARK: Sending

    func send(text: String) {
        guard user != nil, streamingChatID == nil else { return }
        let trimmed = text.trimmed
        guard !trimmed.isEmpty else { return }
        let chatID = ensureChatForSending()
        guard let index = chats.firstIndex(where: { $0.id == chatID }) else { return }

        // Drop a failed or stopped tail so a new try does not stack on it.
        if let last = chats[index].messages.last, last.role == .assistant, last.status == .failed || last.status == .stopped {
            chats[index].messages.removeLast()
        }

        chats[index].messages.append(ChatMessage(role: .user, text: trimmed))
        if chats[index].title.isEmpty { chats[index].title = Self.makeTitle(from: trimmed) }
        chats[index].updatedAt = Date()

        let history = buildHistory(messages: chats[index].messages)
        appendPlaceholderAndStart(chatID: chatID, history: history)
    }

    func retry() {
        guard user != nil, streamingChatID == nil, let chatID = currentChatID,
              let index = chats.firstIndex(where: { $0.id == chatID }) else { return }
        guard let last = chats[index].messages.last, last.role == .assistant,
              last.status == .failed || last.status == .stopped else { return }
        chats[index].messages.removeLast()
        guard chats[index].messages.contains(where: { $0.role == .user }) else {
            persist()
            return
        }
        chats[index].updatedAt = Date()
        let history = buildHistory(messages: chats[index].messages)
        appendPlaceholderAndStart(chatID: chatID, history: history)
    }

    func stop() {
        streamingTask?.cancel()
    }

    private func ensureChatForSending() -> UUID {
        if let chat = currentChat { return chat.id }
        let chat = Chat(mode: selectedMode, modelID: defaultModelID)
        chats.insert(chat, at: 0)
        currentChatID = chat.id
        persist()
        return chat.id
    }

    private func appendPlaceholderAndStart(chatID: UUID, history: [WireMessage]) {
        guard let index = chats.firstIndex(where: { $0.id == chatID }) else { return }
        let model = ModelOption.byID(chats[index].modelID)
        var placeholder = ChatMessage(role: .assistant, status: .streaming)
        placeholder.modelName = model.name
        chats[index].messages.append(placeholder)
        persist()
        startStream(chatID: chatID, modelID: model.id, history: history)
    }

    private func buildHistory(messages: [ChatMessage]) -> [WireMessage] {
        var out: [WireMessage] = []
        for message in messages {
            switch message.role {
            case .user:
                if !message.text.isEmpty {
                    out.append(WireMessage(role: "user", content: message.text))
                }
            case .assistant:
                if message.status == .done || message.status == .stopped, !message.text.isEmpty {
                    out.append(WireMessage(role: "assistant", content: message.text))
                }
            }
        }
        if out.count > 40 { out = Array(out.suffix(40)) }
        while let first = out.first, first.role != "user" { out.removeFirst() }
        return out
    }

    private static func makeTitle(from text: String) -> String {
        let flat = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        if flat.count <= 48 { return flat }
        return String(flat.prefix(48)).trimmed + "..."
    }

    // MARK: Free session

    /// Returns an active free-mode session for the model, admitting a new one
    /// when needed. Follows the CLI's fallback protocol (no catalog headers):
    /// GET /api/v1/freebuff/session, then POST /api/v1/freebuff/session/admission.
    private func ensureSession(modelID: String) async throws -> ActiveSession {
        if let current = activeSession, current.model == modelID, current.expiresAt > Date().addingTimeInterval(45) {
            return current
        }
        activeSession = nil
        guard let token = user?.authToken else {
            throw APIError(status: 401, code: "unauthorized", message: "You are not signed in.")
        }
        if let existing = try? await api.getSession(token: token, instanceID: installID),
           existing.status == "active", existing.model == modelID {
            let session = ActiveSession(model: modelID, expiresAt: existing.expiryDate)
            if session.expiresAt > Date().addingTimeInterval(45) {
                activeSession = session
                return session
            }
        }
        let admitted = try await api.admitSession(token: token, modelID: modelID)
        guard admitted.status == "active" else {
            throw APIError.sessionRefusal(admitted)
        }
        let session = ActiveSession(model: admitted.model ?? modelID, expiresAt: admitted.expiryDate)
        activeSession = session
        return session
    }

    // MARK: Streaming

    private func startStream(chatID: UUID, modelID: String, history: [WireMessage]) {
        guard let token = user?.authToken, let chat = chats.first(where: { $0.id == chatID }) else { return }
        var wire: [WireMessage] = [WireMessage(role: "system", content: chat.mode.systemPrompt)]
        wire.append(contentsOf: history)
        let runID = UUID().uuidString.lowercased()
        let client = clientID

        streamText = ""
        streamReasoning = ""
        lastFlushAt = .distantPast
        streamStartedAt = Date()
        isStreaming = true
        streamingChatID = chatID

        streamingTask = Task { [weak self] in
            guard let self else { return }
            var attempt = 0
            while true {
                attempt += 1
                do {
                    _ = try await self.ensureSession(modelID: modelID)
                    let stream = self.api.streamChat(
                        token: token,
                        modelID: modelID,
                        messages: wire,
                        clientID: client,
                        runID: runID
                    )
                    for try await event in stream {
                        if Task.isCancelled { break }
                        self.consume(event, chatID: chatID)
                    }
                    self.finishStream(chatID: chatID, errorText: nil, stopped: Task.isCancelled)
                    return
                } catch {
                    if Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled {
                        self.finishStream(chatID: chatID, errorText: nil, stopped: true)
                        return
                    }
                    if let apiError = error as? APIError {
                        if apiError.status == 401 {
                            self.finishStream(chatID: chatID, errorText: apiError.errorDescription, stopped: false)
                            self.signOut(reason: "Your sign-in expired. Please sign in again.")
                            return
                        }
                        if apiError.endsSession, attempt == 1, self.streamText.isEmpty, self.streamReasoning.isEmpty {
                            // The session ended or was taken over: admit a new one and retry once.
                            self.activeSession = nil
                            continue
                        }
                        self.finishStream(chatID: chatID, errorText: apiError.errorDescription, stopped: false)
                        return
                    }
                    self.finishStream(chatID: chatID, errorText: self.errorText(error), stopped: false)
                    return
                }
            }
        }
    }

    private func consume(_ event: StreamEvent, chatID: UUID) {
        switch event {
        case .text(let value):
            streamText += value
        case .reasoning(let value):
            streamReasoning += value
        }
        let now = Date()
        if now.timeIntervalSince(lastFlushAt) >= 0.06 {
            lastFlushAt = now
            flushStream(chatID: chatID)
        }
    }

    private func flushStream(chatID: UUID) {
        guard let index = chats.firstIndex(where: { $0.id == chatID }),
              let lastIndex = chats[index].messages.indices.last,
              chats[index].messages[lastIndex].role == .assistant else { return }
        if chats[index].messages[lastIndex].text != streamText {
            chats[index].messages[lastIndex].text = streamText
        }
        if chats[index].messages[lastIndex].reasoning != streamReasoning {
            chats[index].messages[lastIndex].reasoning = streamReasoning
        }
    }

    private func finishStream(chatID: UUID, errorText: String?, stopped: Bool) {
        flushStream(chatID: chatID)
        if let index = chats.firstIndex(where: { $0.id == chatID }),
           let lastIndex = chats[index].messages.indices.last,
           chats[index].messages[lastIndex].role == .assistant {
            var message = chats[index].messages[lastIndex]
            if let errorText, !errorText.isEmpty {
                message.status = .failed
                message.errorText = errorText
            } else if stopped {
                message.status = .stopped
            } else {
                message.status = .done
            }
            message.duration = max(0, Date().timeIntervalSince(streamStartedAt))
            chats[index].messages[lastIndex] = message
            chats[index].updatedAt = Date()
        }
        isStreaming = false
        streamingChatID = nil
        streamingTask = nil
        streamText = ""
        streamReasoning = ""
        persist()
    }

    // MARK: Helpers

    private func errorText(_ error: Error) -> String {
        if let apiError = error as? APIError {
            return apiError.errorDescription ?? apiError.message
        }
        if let localized = error as? LocalizedError, let description = localized.errorDescription, !description.isEmpty {
            return description
        }
        return error.localizedDescription
    }

    private func persist() {
        ChatPersistence.save(chats)
    }
}

/// Local chat storage in Application Support. Nothing leaves the device
/// except the messages sent to Freebuff when the user sends a message.
enum ChatPersistence {
    private static func fileURL() -> URL? {
        let fileManager = FileManager.default
        guard let base = try? fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else {
            return nil
        }
        let directory = base.appendingPathComponent("FreebuffLiteNative", isDirectory: true)
        if !fileManager.fileExists(atPath: directory.path) {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory.appendingPathComponent("chats.json")
    }

    static func load() -> [Chat] {
        guard let url = fileURL(), let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Chat].self, from: data)) ?? []
    }

    static func save(_ chats: [Chat]) {
        guard let url = fileURL(), let data = try? JSONEncoder().encode(chats) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
