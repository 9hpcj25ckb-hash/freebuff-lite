import Foundation
import SwiftUI

/// App state: sign-in, local free chats, Freebuff Cloud chat history
/// (read-only), and one active reply stream at a time.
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

    // Cloud history state (read-only)
    @Published private(set) var cloudLoading: Bool = false
    @Published private(set) var cloudError: String?
    @Published private(set) var cloudLoadingChatIDs: Set<String> = []
    @Published private(set) var cloudChatErrors: [String: String] = [:]

    private let api = FreebuffAPI()
    private let clientID: String

    private struct ActiveSession {
        let model: String
        let instanceID: String
        let expiresAt: Date
    }

    private struct PendingLogin {
        let fingerprintId: String
        let fingerprintHash: String
        let expiresAtRaw: String
        let expiresAt: Date
        let loginUrl: URL
    }

    private struct LoadedTranscript {
        let signature: String
        let at: Date
    }

    private var activeSession: ActiveSession?
    private var claimID: String = ""
    private var streamingTask: Task<Void, Never>?
    private var loginPollTask: Task<Void, Never>?
    private var pendingLogin: PendingLogin?

    private var cloudRefreshTask: Task<Void, Never>?
    private var cloudTranscriptTasks: [String: Task<Void, Never>] = [:]
    private var cloudTranscriptLoaded: [String: LoadedTranscript] = [:]
    private var cloudLastRefresh: Date?

    private var streamText = ""
    private var streamReasoning = ""
    private var lastFlushAt = Date.distantPast
    private var streamStartedAt = Date()

    private static let cloudFreshSeconds: TimeInterval = 60
    private static let transcriptFreshSeconds: TimeInterval = 300

    // MARK: Init

    init() {
        let defaults = UserDefaults.standard
        if let saved = defaults.string(forKey: "clientID"), !saved.isEmpty {
            clientID = saved
        } else {
            let value = UUID().uuidString.lowercased()
            defaults.set(value, forKey: "clientID")
            clientID = value
        }
        defaultModelID = defaults.string(forKey: "defaultModelID") ?? ModelOption.defaultID
        claimID = defaults.string(forKey: "sessionClaimID") ?? ""

        var loaded = ChatPersistence.load()
        for chatIndex in loaded.indices {
            for messageIndex in loaded[chatIndex].messages.indices where loaded[chatIndex].messages[messageIndex].status == .streaming {
                loaded[chatIndex].messages[messageIndex].status = .stopped
            }
        }
        chats = CloudCacheStore.load() + loaded

        if let savedUser = KeychainStore.load(), !savedUser.authToken.isEmpty {
            user = savedUser
            if let latest = loaded.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
                currentChatID = latest.id
                selectedMode = latest.mode
            }
            Task { [weak self] in
                guard let self else { return }
                await self.validateSavedToken()
                if self.user != nil {
                    self.refreshCloud(force: true)
                }
            }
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
        cloudTranscriptLoaded = [:]
        if currentChatID == nil, let latest = chats.filter({ !$0.isCloud }).sorted(by: { $0.updatedAt > $1.updatedAt }).first {
            currentChatID = latest.id
            selectedMode = latest.mode
        }
        refreshCloud(force: true)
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
        claimID = ""
        UserDefaults.standard.removeObject(forKey: "sessionClaimID")
        cloudRefreshTask?.cancel()
        cloudRefreshTask = nil
        for task in cloudTranscriptTasks.values { task.cancel() }
        cloudTranscriptTasks = [:]
        cloudTranscriptLoaded = [:]
        cloudLastRefresh = nil
        cloudLoading = false
        cloudError = nil
        cloudLoadingChatIDs = []
        cloudChatErrors = [:]
        user = nil
        currentChatID = nil
        chats = []
        ChatPersistence.save([])
        CloudCacheStore.save([])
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
        if let chat = currentChat, !chat.isCloud, !chat.modelID.isEmpty {
            return ModelOption.byID(chat.modelID)
        }
        return ModelOption.byID(defaultModelID)
    }

    /// Chats of one section: pinned first, then newest first.
    func chats(in mode: ChatMode) -> [Chat] {
        chats.filter { $0.mode == mode }.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    func select(chat: Chat) {
        currentChatID = chat.id
        selectedMode = chat.mode
        if let cloudID = chat.cloudID, let current = chats.first(where: { $0.id == chat.id }) {
            loadCloudTranscriptIfNeeded(cloudID: cloudID, chat: current, force: false)
        }
    }

    func openBuffy() {
        selectedMode = .buffy
        if let latest = chats(in: .buffy).first(where: { !$0.isCloud }) {
            currentChatID = latest.id
        } else {
            newChat(mode: .buffy)
        }
    }

    func newChat(mode: ChatMode) {
        selectedMode = mode
        if let empty = chats.first(where: { !$0.isCloud && $0.mode == mode && $0.messages.isEmpty }) {
            currentChatID = empty.id
            return
        }
        let chat = Chat(mode: mode, modelID: defaultModelID)
        chats.insert(chat, at: 0)
        currentChatID = chat.id
        persist()
    }

    func delete(chatID: UUID) {
        guard let chat = chats.first(where: { $0.id == chatID }), !chat.isCloud else { return }
        if streamingChatID == chatID { stop() }
        chats.removeAll { $0.id == chatID }
        if currentChatID == chatID { currentChatID = nil }
        persist()
    }

    func selectModel(_ id: String) {
        defaultModelID = id
        UserDefaults.standard.set(id, forKey: "defaultModelID")
        if let index = chats.firstIndex(where: { $0.id == currentChatID }), !chats[index].isCloud, chats[index].messages.isEmpty {
            chats[index].modelID = id
            persist()
        }
    }

    // MARK: Sending (local free chats)

    func send(text: String) {
        guard user != nil, streamingChatID == nil else { return }
        let trimmed = text.trimmed
        guard !trimmed.isEmpty else { return }
        let chatID = ensureChatForSending()
        guard let index = chats.firstIndex(where: { $0.id == chatID }), !chats[index].isCloud else { return }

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
              let index = chats.firstIndex(where: { $0.id == chatID }), !chats[index].isCloud else { return }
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
        if let chat = currentChat, !chat.isCloud { return chat.id }
        if let empty = chats.first(where: { !$0.isCloud && $0.mode == selectedMode && $0.messages.isEmpty }) {
            currentChatID = empty.id
            return empty.id
        }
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
        return String(flat.prefix(48)).trimmed + "…"
    }

    // MARK: Free session (CLI multi-session flow)

    private func newClaimID() -> String {
        let value = "cli:" + UUID().uuidString.lowercased()
        claimID = value
        UserDefaults.standard.set(value, forKey: "sessionClaimID")
        return value
    }

    private func attemptID(for claim: String) -> String? {
        guard claim.hasPrefix("cli:") else { return nil }
        let id = String(claim.dropFirst(4))
        return id.isEmpty ? nil : id
    }

    /// Returns an active free-mode session for the model, admitting a new one
    /// when needed. Follows the CLI's requestFreebuffSession flow
    /// (`cli/src/utils/freebuff-session-api.ts`) in fallback mode:
    /// GET /api/v1/freebuff/session, DELETE the old claim when the model
    /// changes, then POST /api/v1/freebuff/session/admission for the model.
    private func ensureSession(modelID: String) async throws -> ActiveSession {
        if let current = activeSession, current.model == modelID, current.expiresAt > Date().addingTimeInterval(60) {
            return current
        }
        activeSession = nil
        guard let token = user?.authToken else {
            throw APIError(status: 401, code: "unauthorized", message: "You are not signed in.")
        }
        var claim = claimID
        if claim.isEmpty { claim = newClaimID() }

        let existing = try await api.getSession(token: token, claimID: claim)
        switch existing.status {
        case "active":
            let sameModel = existing.model == modelID
            if sameModel, existing.expiryDate > Date().addingTimeInterval(60) {
                let session = ActiveSession(
                    model: existing.model ?? modelID,
                    instanceID: existing.instanceId?.nilIfEmpty ?? claim,
                    expiresAt: existing.expiryDate
                )
                activeSession = session
                return session
            }
            // This claim holds an hour on another model (or one about to end):
            // end it first, like the CLI does when the user picks a new model.
            let released = try await api.releaseSession(token: token, claimID: claim, attemptID: attemptID(for: claim))
            let endStatus = released.status
            guard endStatus == "ended" || endStatus == "none" || endStatus == "superseded" else {
                throw APIError(
                    status: 0,
                    code: endStatus,
                    message: released.message ?? "Freebuff did not confirm that the previous free session ended. Tap Try again to continue."
                )
            }
            claim = newClaimID()
        case "none", "ended", "superseded":
            // No live session on this claim. A used claim is single-use, so
            // admit the new hour on a fresh claim id.
            claim = newClaimID()
        default:
            throw APIError.sessionRefusal(existing)
        }

        let admitted = try await api.admitSession(
            token: token,
            modelID: modelID,
            claimID: claim,
            attemptID: attemptID(for: claim)
        )
        if admitted.status == "purchase_claim_released" {
            _ = newClaimID()
            throw APIError.sessionRefusal(admitted)
        }
        guard admitted.status == "active" else {
            throw APIError.sessionRefusal(admitted)
        }
        let instanceID = admitted.instanceId?.nilIfEmpty ?? claim
        if instanceID != claim {
            claimID = instanceID
            UserDefaults.standard.set(instanceID, forKey: "sessionClaimID")
        }
        let session = ActiveSession(
            model: admitted.model ?? modelID,
            instanceID: instanceID,
            expiresAt: admitted.expiryDate
        )
        activeSession = session
        return session
    }

    // MARK: Streaming

    private func startStream(chatID: UUID, modelID: String, history: [WireMessage]) {
        guard let token = user?.authToken,
              let chat = chats.first(where: { $0.id == chatID }),
              !chat.isCloud else { return }
        let option = ModelOption.byID(modelID)
        let agentID = option.agentID.isEmpty ? ModelOption.byID(ModelOption.defaultID).agentID : option.agentID
        var wire: [WireMessage] = [WireMessage(role: "system", content: chat.mode.systemPrompt)]
        wire.append(contentsOf: history)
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
            var runID: String?
            var finalStatus = "failed"
            var finalError: String?
            var stopped = false
            var authExpired = false

            while true {
                attempt += 1
                do {
                    // 1. A live free-mode session for this model.
                    let session = try await self.ensureSession(modelID: modelID)
                    // 2. A real run on the server. chat/completions rejects a
                    //    run id that was not created here.
                    let run: String
                    if let existing = runID {
                        run = existing
                    } else {
                        run = try await self.api.startAgentRun(token: token, agentID: agentID)
                        runID = run
                    }
                    // 3. Stream the reply.
                    let stream = self.api.streamChat(
                        token: token,
                        modelID: modelID,
                        messages: wire,
                        clientID: client,
                        runID: run,
                        sessionID: session.instanceID
                    )
                    for try await event in stream {
                        if Task.isCancelled { break }
                        self.consume(event, chatID: chatID)
                    }
                    if Task.isCancelled {
                        stopped = true
                        finalStatus = "cancelled"
                    } else {
                        finalStatus = "completed"
                    }
                    break
                } catch {
                    if Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled {
                        stopped = true
                        finalStatus = "cancelled"
                        break
                    }
                    if let apiError = error as? APIError {
                        if apiError.status == 401 {
                            authExpired = true
                            finalStatus = "failed"
                            finalError = apiError.errorDescription
                            break
                        }
                        if apiError.endsSession, attempt == 1, self.streamText.isEmpty, self.streamReasoning.isEmpty {
                            // The session ended or was taken over: admit a new one and retry once.
                            self.activeSession = nil
                            continue
                        }
                        finalStatus = "failed"
                        finalError = apiError.errorDescription
                        break
                    }
                    finalStatus = "failed"
                    finalError = self.errorText(error)
                    break
                }
            }

            if let runID {
                let status = finalStatus
                let message = finalStatus == "failed" ? finalError : nil
                Task { [weak self] in
                    await self?.api.finishAgentRun(token: token, runID: runID, status: status, errorMessage: message)
                }
            }
            self.finishStream(chatID: chatID, errorText: finalError, stopped: stopped)
            if authExpired {
                self.signOut(reason: "Your sign-in expired. Please sign in again.")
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

    // MARK: Cloud history (read-only)

    var hasCloudChats: Bool {
        chats.contains(where: { $0.isCloud })
    }

    func isCloudChatLoading(_ chat: Chat) -> Bool {
        guard let cloudID = chat.cloudID else { return false }
        return cloudLoadingChatIDs.contains(cloudID)
    }

    func cloudChatError(for chat: Chat) -> String? {
        guard let cloudID = chat.cloudID else { return nil }
        return cloudChatErrors[cloudID]
    }

    /// Loads the Cloud chat list when it is missing or older than a minute.
    func refreshCloudIfStale() {
        refreshCloud(force: false)
    }

    /// Loads the Cloud chat list and project list, then merges them into the
    /// sidebar. `force` reloads even when the last load is recent.
    func refreshCloud(force: Bool) {
        guard let token = user?.authToken else { return }
        if cloudRefreshTask != nil { return }
        if !force, let last = cloudLastRefresh, Date().timeIntervalSince(last) < Self.cloudFreshSeconds { return }
        cloudLoading = true
        cloudError = nil
        cloudRefreshTask = Task { [weak self] in
            guard let self else { return }
            do {
                let projects = try await self.api.cloudProjects(token: token)
                let summaries = try await self.api.cloudChats(token: token)
                if Task.isCancelled { return }
                self.applyCloud(summaries: summaries, projects: projects)
                self.cloudLastRefresh = Date()
            } catch {
                if Task.isCancelled { return }
                if let apiError = error as? APIError, apiError.status == 401 {
                    self.cloudError = "Your sign-in is not valid. Sign out and sign in again."
                } else {
                    self.cloudError = self.errorText(error)
                }
            }
            self.cloudLoading = false
            self.cloudRefreshTask = nil
        }
    }

    private func cloudMode(for summary: CloudChatSummary, projectModes: [String: String], existing: Chat?, projectID: String?) -> ChatMode {
        // Same rules as the official app (`common/src/desktop-cloud/workspace-mode.ts`).
        if summary.buffy { return .buffy }
        if summary.hasDeviceExecution { return .code }
        guard let projectID else { return .chat }
        if let projectMode = projectModes[projectID] {
            return projectMode == "chat" ? .chat : .code
        }
        if let existing, existing.cloudProjectID == projectID {
            return existing.mode
        }
        return .code
    }

    private func applyCloud(summaries: [CloudChatSummary], projects: [CloudProject]) {
        var projectNames: [String: String] = [:]
        var projectModes: [String: String] = [:]
        for project in projects where !project.id.isEmpty {
            projectNames[project.id] = project.name
            projectModes[project.id] = (project.mode?.nilIfEmpty ?? "code").lowercased()
        }

        var existingByCloudID: [String: Chat] = [:]
        var local: [Chat] = []
        for chat in chats {
            if let cloudID = chat.cloudID {
                existingByCloudID[cloudID] = chat
            } else {
                local.append(chat)
            }
        }

        var cloudChats: [Chat] = []
        var seen = Set<String>()
        for summary in summaries {
            guard !summary.id.isEmpty, !seen.contains(summary.id) else { continue }
            // Archived chats and side chats stay out of the main list, like
            // the official `listChats`.
            if summary.archivedAt?.nilIfEmpty != nil { continue }
            if summary.sideOf?.nilIfEmpty != nil { continue }
            seen.insert(summary.id)

            let existing = existingByCloudID[summary.id]
            let projectID = summary.projectId?.nilIfEmpty
            let mode = cloudMode(for: summary, projectModes: projectModes, existing: existing, projectID: projectID)
            var projectName: String? = projectID.flatMap { projectNames[$0] }
            if projectName == nil, let existing, existing.cloudProjectID == projectID {
                projectName = existing.projectName
            }
            let updated = CloudDates.parse(summary.lastActiveAt)
                ?? CloudDates.parse(summary.updatedAt)
                ?? existing?.updatedAt
                ?? Date()
            let model = summary.latestRun?.model?.nilIfEmpty ?? existing?.modelID ?? ""

            var chat = existing ?? Chat(
                id: CloudIdentity.stableUUID(forCloudID: summary.id),
                mode: mode,
                title: summary.title.trimmed,
                modelID: model,
                messages: [],
                createdAt: CloudDates.parse(summary.latestRun?.createdAt) ?? updated,
                updatedAt: updated
            )
            chat.mode = mode
            if !summary.title.trimmed.isEmpty { chat.title = summary.title.trimmed }
            chat.modelID = model
            chat.updatedAt = updated
            chat.cloudID = summary.id
            chat.cloudProjectID = projectID
            chat.projectName = projectName
            chat.cloudSharedBy = summary.sharedBy?.displayName
            chat.cloudHasDeviceExecution = summary.hasDeviceExecution
            chat.cloudUpdatedAt = CloudDates.parse(summary.updatedAt)
            chat.isPinned = summary.pinnedAt?.nilIfEmpty != nil
            cloudChats.append(chat)
        }

        chats = cloudChats + local
        if let currentChatID, !chats.contains(where: { $0.id == currentChatID }) {
            self.currentChatID = nil
        }
        CloudCacheStore.save(cloudChats)
    }

    private func transcriptSignature(_ chat: Chat) -> String {
        let stamp = chat.cloudUpdatedAt.map { String(Int($0.timeIntervalSince1970)) } ?? "0"
        return "\(stamp)|\(chat.modelID)|\(chat.title)"
    }

    /// Loads one Cloud chat with its runs and events, then builds the
    /// transcript. Uses the cached messages when they are fresh.
    func loadCloudTranscriptIfNeeded(cloudID: String, chat: Chat, force: Bool) {
        guard let token = user?.authToken else { return }
        if cloudLoadingChatIDs.contains(cloudID) { return }
        let signature = transcriptSignature(chat)
        if !force, !chat.messages.isEmpty,
           let loaded = cloudTranscriptLoaded[cloudID],
           loaded.signature == signature,
           Date().timeIntervalSince(loaded.at) < Self.transcriptFreshSeconds {
            cloudChatErrors[cloudID] = nil
            return
        }

        cloudLoadingChatIDs.insert(cloudID)
        cloudChatErrors[cloudID] = nil
        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let detail = try await self.api.cloudChat(token: token, id: cloudID)
                let runs = try await self.api.cloudRuns(token: token, chatID: cloudID)
                let turns = try await self.loadCloudTurns(token: token, runs: runs)
                if Task.isCancelled { return }
                self.applyCloudTranscript(cloudID: cloudID, detail: detail, turns: turns)
            } catch {
                if Task.isCancelled { return }
                if let apiError = error as? APIError, apiError.status == 401 {
                    self.cloudChatErrors[cloudID] = "Your sign-in is not valid. Sign out and sign in again."
                } else {
                    self.cloudChatErrors[cloudID] = self.errorText(error)
                }
            }
            self.cloudLoadingChatIDs.remove(cloudID)
            self.cloudTranscriptTasks[cloudID] = nil
        }
        cloudTranscriptTasks[cloudID] = task
    }

    /// Reloads the Cloud chat shown on screen. Also retries a failed load.
    func reloadCloudTranscript() {
        guard let current = currentChat, let cloudID = current.cloudID else { return }
        loadCloudTranscriptIfNeeded(cloudID: cloudID, chat: current, force: true)
    }

    /// Fetches events for every run, a few runs at a time, and builds turns.
    private func loadCloudTurns(token: String, runs: [CloudRun]) async throws -> [CloudTurn] {
        let ordered = runs.filter { !$0.id.isEmpty }.sorted { lhs, rhs in
            let left = lhs.startDate ?? .distantPast
            let right = rhs.startDate ?? .distantPast
            if left != right { return left < right }
            return lhs.id < rhs.id
        }
        guard !ordered.isEmpty else { return [] }

        let api = self.api
        var results: [String: CloudTurn] = [:]
        try await withThrowingTaskGroup(of: (String, CloudTurn?).self) { group in
            var nextIndex = 0
            let limit = 4
            while nextIndex < limit && nextIndex < ordered.count {
                let run = ordered[nextIndex]
                nextIndex += 1
                group.addTask {
                    let events = try await api.cloudEvents(token: token, runID: run.id)
                    return (run.id, CloudTranscript.build(run: run, events: events))
                }
            }
            while let (runID, turn) = try await group.next() {
                if let turn { results[runID] = turn }
                if nextIndex < ordered.count {
                    let run = ordered[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        let events = try await api.cloudEvents(token: token, runID: run.id)
                        return (run.id, CloudTranscript.build(run: run, events: events))
                    }
                }
            }
        }
        return ordered.compactMap { results[$0.id] }
    }

    private func applyCloudTranscript(cloudID: String, detail: CloudChatSummary, turns: [CloudTurn]) {
        guard let index = chats.firstIndex(where: { $0.cloudID == cloudID }) else { return }
        var messages: [ChatMessage] = []
        for turn in turns {
            if !turn.userText.isEmpty {
                var user = ChatMessage(role: .user, text: turn.userText)
                if let date = turn.userDate { user.createdAt = date }
                messages.append(user)
            }
            messages.append(turn.assistant)
        }
        chats[index].messages = messages
        if let title = detail.title.trimmed.nilIfEmpty {
            chats[index].title = title
        } else if chats[index].title.isEmpty, let preview = detail.latestRun?.promptPreview?.trimmed.nilIfEmpty {
            chats[index].title = Self.makeTitle(from: preview)
        }
        if let updated = CloudDates.parse(detail.updatedAt) {
            chats[index].cloudUpdatedAt = updated
        }
        if let model = detail.latestRun?.model?.trimmed.nilIfEmpty {
            chats[index].modelID = model
        }
        let signature = transcriptSignature(chats[index])
        cloudTranscriptLoaded[cloudID] = LoadedTranscript(signature: signature, at: Date())
        CloudCacheStore.save(chats.filter { $0.isCloud })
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
        ChatPersistence.save(chats.filter { !$0.isCloud })
    }
}

/// Local chat storage in Application Support. Holds chats written on this
/// device only; Cloud chats are cached separately by `CloudCacheStore`.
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
        let decoded = (try? JSONDecoder().decode([Chat].self, from: data)) ?? []
        return decoded.filter { !$0.isCloud }
    }

    static func save(_ chats: [Chat]) {
        guard let url = fileURL(), let data = try? JSONEncoder().encode(chats.filter { !$0.isCloud }) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
