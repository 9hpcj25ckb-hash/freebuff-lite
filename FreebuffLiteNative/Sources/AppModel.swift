import Foundation
import SwiftUI
import UIKit
import UserNotifications

/// App state: web sign-in (freebuff.com session cookies, with an optional
/// browser-code fallback), cloud chats from freebuff.com, the real Buffy
/// thread, the server model catalog, and one active reply stream at a time.
@MainActor
final class AppModel: ObservableObject {
    @Published var user: LoginUser?
    @Published private(set) var chats: [Chat] = []
    @Published var currentChatID: UUID?
    @Published var selectedMode: ChatMode = .code
    @Published var defaultModelID: String
    @Published private(set) var models: [ModelOption] = ModelOption.fallback
    @Published private(set) var modelsLoading = false
    @Published private(set) var modelsError: String?
    @Published var isStreaming: Bool = false
    @Published private(set) var streamingChatID: UUID?

    // Login state
    @Published var loginError: String?
    @Published private(set) var isLoginPending: Bool = false
    @Published var loginSheet: LoginSheetItem?
    @Published var statusNotice: String?
    @Published var showWebLogin = false

    // Cloud history state
    @Published private(set) var cloudLoading: Bool = false
    @Published private(set) var cloudError: String?
    @Published private(set) var cloudLoadingChatIDs: Set<String> = []
    @Published private(set) var cloudChatErrors: [String: String] = [:]

    // Buffy state
    @Published private(set) var buffyChatID: String?
    @Published private(set) var buffyInfo: BuffyInfo?
    @Published private(set) var buffyLoading: Bool = false
    @Published private(set) var buffyError: String?

    // Settings state
    @Published var showSettings = false
    @Published var themeMode: ThemeMode {
        didSet { UserDefaults.standard.set(themeMode.rawValue, forKey: "themeMode") }
    }
    @Published var replyAlertsEnabled: Bool {
        didSet { UserDefaults.standard.set(replyAlertsEnabled, forKey: "replyAlertsEnabled") }
    }
    @Published private(set) var notificationsDenied = false
    @Published private(set) var usageStatus: FreebuffSession?
    @Published private(set) var usageSummary: UsageSummary?
    @Published private(set) var usageLoading = false
    @Published private(set) var usageError: String?
    @Published private(set) var storageBytes: Int64 = 0
    @Published private(set) var storageChatCount: Int = 0

    private var api = WebAPI()
    private let cliAPI = CLILoginAPI()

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

    private struct ActiveRunSeed {
        let run: CloudRun
        let accumulator: CloudRunAccumulator
    }

    private var streamingTask: Task<Void, Never>?
    private var activeRunID: String?
    private var streamStartedAt = Date()
    private var loginPollTask: Task<Void, Never>?
    private var pendingLogin: PendingLogin?

    private var cloudRefreshTask: Task<Void, Never>?
    private var cloudTranscriptTasks: [String: Task<Void, Never>] = [:]
    private var cloudTranscriptLoaded: [String: LoadedTranscript] = [:]
    private var cloudLastRefresh: Date?

    private var buffyTask: Task<Void, Never>?
    private var greetedBuffyIDs: Set<String> = []

    private var usageTask: Task<Void, Never>?
    private var usageLastLoaded: Date?

    private static let cloudFreshSeconds: TimeInterval = 60
    private static let transcriptFreshSeconds: TimeInterval = 300

    // MARK: Init

    init() {
        let defaults = UserDefaults.standard
        defaultModelID = defaults.string(forKey: "defaultModelID") ?? ModelOption.defaultID
        themeMode = ThemeMode(rawValue: defaults.string(forKey: "themeMode") ?? "") ?? .system
        replyAlertsEnabled = defaults.bool(forKey: "replyAlertsEnabled")
        buffyChatID = defaults.string(forKey: "buffyChatID")?.nilIfEmpty

        _ = CookieStore.restore()
        let cachedModels = ModelCatalogCache.load()
        if !cachedModels.isEmpty {
            models = cachedModels
        }

        // Local-only v2 chats (including the fake local Buffy) are obsolete:
        // every chat is now a real freebuff.com cloud chat.
        LocalChatStore.clear()

        var cached = CloudCacheStore.load()
        for chatIndex in cached.indices {
            for messageIndex in cached[chatIndex].messages.indices where cached[chatIndex].messages[messageIndex].status == .streaming {
                cached[chatIndex].messages[messageIndex].status = .stopped
            }
        }
        chats = cached
        refreshStorageStats()

        let savedUser = KeychainStore.load()
        let hasSession = CookieStore.hasAuthCookie() || savedUser?.authToken.nilIfEmpty != nil
        if let savedUser, hasSession {
            user = savedUser
            api.token = savedUser.authToken.nilIfEmpty
            if let latest = chats.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
                currentChatID = latest.id
                selectedMode = latest.mode
            }
            Task { [weak self] in
                await self?.bootstrapSession()
            }
        } else if CookieStore.hasAuthCookie() {
            Task { [weak self] in
                await self?.bootstrapSession()
            }
        }
    }

    private func bootstrapSession() async {
        let ok = await validateSession()
        guard ok, user != nil else { return }
        refreshCloud(force: true)
        loadModels(force: false)
        loadBuffy(force: true)
    }

    // MARK: Session validation

    @discardableResult
    private func validateSession() async -> Bool {
        let api = self.api
        do {
            let auth = try await api.workspaceAuth()
            if let workspaceUser = auth.user, !workspaceUser.id.isEmpty {
                applyWorkspaceUser(workspaceUser)
                if user == nil {
                    completeLogin(LoginUser(id: workspaceUser.id, name: workspaceUser.name, email: workspaceUser.email, authToken: ""))
                }
                return true
            }
            // The workspace auth route does not know this session; a stored
            // bearer token may still work on the workspace gateway.
            if await validateWithBearer() { return true }
            if auth.pending == true { return user != nil }
            signOut(reason: "Your sign-in expired. Please sign in again.")
            return false
        } catch let error as APIError where error.status == 401 || error.status == 403 {
            if await validateWithBearer() { return true }
            signOut(reason: "Your sign-in expired. Please sign in again.")
            return false
        } catch {
            // Network problem: keep the saved sign-in and try again later.
            return user != nil
        }
    }

    /// Checks the optional CLI browser-code token against the workspace
    /// gateway (workspace auth, then the history endpoint).
    private func validateWithBearer() async -> Bool {
        guard let token = user?.authToken.nilIfEmpty else { return false }
        let bearerAPI = WebAPI(token: token, forceBearer: true)
        do {
            let auth = try await bearerAPI.workspaceAuth()
            if let workspaceUser = auth.user, !workspaceUser.id.isEmpty {
                CookieStore.clear()
                applyWorkspaceUser(workspaceUser, token: token)
                if user == nil {
                    completeLogin(LoginUser(id: workspaceUser.id, name: workspaceUser.name, email: workspaceUser.email, authToken: token))
                }
                return true
            }
            if (try? await bearerAPI.cloudChatsPage(limit: 1)) != nil {
                CookieStore.clear()
                api.token = token
                await refreshProfileWithCLI(token: token)
                return true
            }
        } catch {
            return false
        }
        return false
    }

    private func refreshProfileWithCLI(token: String) async {
        guard let fresh = try? await cliAPI.me(token: token) else { return }
        guard var account = user else { return }
        if let id = fresh.id?.nilIfEmpty { account.id = id }
        if let email = fresh.email?.nilIfEmpty { account.email = email }
        if let name = fresh.name?.nilIfEmpty { account.name = name }
        user = account
        KeychainStore.save(account)
    }

    private func applyWorkspaceUser(_ workspaceUser: WorkspaceUser, token: String? = nil) {
        var account = user ?? LoginUser(id: workspaceUser.id, name: workspaceUser.name, email: workspaceUser.email, authToken: token ?? "")
        if !workspaceUser.id.isEmpty { account.id = workspaceUser.id }
        if let name = workspaceUser.name?.nilIfEmpty { account.name = name }
        if let email = workspaceUser.email?.nilIfEmpty { account.email = email }
        if let token { account.authToken = token }
        user = account
        api.token = account.authToken.nilIfEmpty
        KeychainStore.save(account)
    }

    func refreshAccount() {
        guard user != nil else { return }
        Task { [weak self] in
            guard let self else { return }
            _ = await self.validateSession()
            if self.user != nil {
                self.loadModels(force: true)
            }
        }
    }

    // MARK: Login (web in-app browser + optional browser code)

    func beginWebLogin() {
        loginError = nil
        statusNotice = nil
        showWebLogin = true
    }

    func cancelWebLogin() {
        showWebLogin = false
    }

    /// Called by the in-app web sign-in after freebuff.com set its session cookies.
    func finishWebLogin(user workspaceUser: WorkspaceUser, cookies: [HTTPCookie]) {
        CookieStore.save(cookies)
        showWebLogin = false
        var account = LoginUser(id: workspaceUser.id, name: workspaceUser.name, email: workspaceUser.email, authToken: "")
        if account.id.isEmpty { account.id = "me" }
        completeLogin(account)
    }

    func beginLogin() {
        guard !isLoginPending else { return }
        loginError = nil
        statusNotice = nil
        isLoginPending = true
        let fingerprintId = "freebuff-lite-ios-" + UUID().uuidString.lowercased()
        Task { [weak self] in
            guard let self else { return }
            do {
                let code = try await self.cliAPI.requestLoginCode(fingerprintId: fingerprintId)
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
                self.pendingLogin = pending
                self.loginSheet = LoginSheetItem(url: url)
                self.startLoginPolling()
            } catch {
                self.isLoginPending = false
                self.loginError = self.errorTextFor(error)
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
                    let result = try await self.cliAPI.pollLogin(
                        fingerprintId: pending.fingerprintId,
                        fingerprintHash: pending.fingerprintHash,
                        expiresAt: pending.expiresAtRaw
                    )
                    if case .approved(let loggedIn) = result {
                        self.finishCLILogin(loggedIn)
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

    private func finishCLILogin(_ loggedIn: LoginUser) {
        loginPollTask?.cancel()
        loginPollTask = nil
        pendingLogin = nil
        loginSheet = nil
        isLoginPending = false
        Task { [weak self] in
            guard let self else { return }
            var account = loggedIn
            if account.id.isEmpty { account.id = "me" }
            let bearerAPI = WebAPI(token: account.authToken, forceBearer: true)
            var accepted = false
            do {
                let auth = try await bearerAPI.workspaceAuth()
                if let workspaceUser = auth.user, !workspaceUser.id.isEmpty {
                    account.id = workspaceUser.id
                    if let name = workspaceUser.name?.nilIfEmpty { account.name = name }
                    if let email = workspaceUser.email?.nilIfEmpty { account.email = email }
                    accepted = true
                } else if (try? await bearerAPI.cloudChatsPage(limit: 1)) != nil {
                    accepted = true
                }
            } catch let error as APIError where error.status == 401 || error.status == 403 {
                if (try? await bearerAPI.cloudChatsPage(limit: 1)) != nil {
                    accepted = true
                } else {
                    self.loginError = "This browser sign-in is not accepted by freebuff.com's workspace. Use “Sign in at freebuff.com” instead."
                }
            } catch {
                // Network problem: keep the sign-in; requests retry once online.
                accepted = true
            }
            if accepted {
                CookieStore.clear()
                self.completeLogin(account)
            }
        }
    }

    private func completeLogin(_ account: LoginUser) {
        var account = account
        if account.id.isEmpty { account.id = "me" }
        user = account
        api.token = account.authToken.nilIfEmpty
        KeychainStore.save(account)
        loginError = nil
        statusNotice = nil
        cloudTranscriptLoaded = [:]
        cloudLastRefresh = nil
        if currentChatID == nil, let latest = chats.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
            currentChatID = latest.id
            selectedMode = latest.mode
        }
        refreshCloud(force: true)
        loadModels(force: true)
        loadBuffy(force: true)
    }

    func signOut(reason: String? = nil) {
        streamingTask?.cancel()
        streamingTask = nil
        activeRunID = nil
        loginPollTask?.cancel()
        loginPollTask = nil
        pendingLogin = nil
        loginSheet = nil
        isLoginPending = false
        showWebLogin = false
        isStreaming = false
        streamingChatID = nil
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
        buffyTask?.cancel()
        buffyTask = nil
        usageTask?.cancel()
        usageTask = nil
        usageLastLoaded = nil
        buffyChatID = nil
        buffyInfo = nil
        buffyLoading = false
        buffyError = nil
        usageStatus = nil
        usageSummary = nil
        usageLoading = false
        usageError = nil
        greetedBuffyIDs = []
        UserDefaults.standard.removeObject(forKey: "buffyChatID")
        user = nil
        api.token = nil
        currentChatID = nil
        chats = []
        CloudCacheStore.clearChats()
        CookieStore.clear()
        KeychainStore.clear()
        loginError = nil
        loginSheet = nil
        statusNotice = reason
        refreshStorageStats()
    }

    // MARK: Models

    /// The default model for new chats, resolved against the server catalog.
    func defaultModel() -> ModelOption {
        if let resolved = ModelOption.resolve(defaultModelID, in: models) { return resolved }
        if let first = models.first { return first }
        return ModelOption.byID(defaultModelID)
    }

    private func modelForChat(_ chat: Chat) -> ModelOption {
        if !chat.modelID.isEmpty {
            if let resolved = ModelOption.resolve(chat.modelID, in: models) { return resolved }
            if chat.isCloud || !chat.messages.isEmpty { return ModelOption.byID(chat.modelID) }
        }
        return defaultModel()
    }

    var activeModel: ModelOption {
        if let chat = currentChat {
            return modelForChat(chat)
        }
        return defaultModel()
    }

    func selectModel(_ id: String) {
        let model = ModelOption.resolve(id, in: models) ?? ModelOption.byID(id)
        defaultModelID = model.key
        UserDefaults.standard.set(model.key, forKey: "defaultModelID")
        if let index = chats.firstIndex(where: { $0.id == currentChatID }), streamingChatID != chats[index].id {
            chats[index].modelID = model.key
            if chats[index].isCloud {
                CloudCacheStore.save(chats)
            }
        }
    }

    func selectDefaultModel(_ id: String) {
        let model = ModelOption.resolve(id, in: models) ?? ModelOption.byID(id)
        defaultModelID = model.key
        UserDefaults.standard.set(model.key, forKey: "defaultModelID")
        if let index = chats.firstIndex(where: { $0.id == currentChatID }),
           streamingChatID != chats[index].id,
           chats[index].messages.isEmpty,
           chats[index].mode != .buffy {
            chats[index].modelID = model.key
        }
    }

    private func reconcileDefaultModel() {
        guard !models.isEmpty else { return }
        if ModelOption.resolve(defaultModelID, in: models) == nil {
            defaultModelID = models[0].key
            UserDefaults.standard.set(defaultModelID, forKey: "defaultModelID")
        }
    }

    func loadModels(force: Bool) {
        guard user != nil else { return }
        if modelsLoading { return }
        if !force, modelsError == nil, !models.isEmpty, models != ModelOption.fallback { return }
        modelsLoading = true
        modelsError = nil
        let api = self.api
        Task { [weak self] in
            guard let self else { return }
            do {
                let fresh = try await api.models()
                if Task.isCancelled { return }
                if !fresh.isEmpty {
                    self.models = fresh
                    ModelCatalogCache.save(fresh)
                    self.reconcileDefaultModel()
                } else if self.models.isEmpty {
                    self.models = ModelOption.fallback
                }
                self.modelsError = nil
            } catch {
                if Task.isCancelled { return }
                if let apiError = error as? APIError, apiError.status == 401 {
                    self.modelsError = "Sign in again to load models."
                } else {
                    self.modelsError = self.errorTextFor(error)
                }
                if self.models.isEmpty {
                    self.models = ModelOption.fallback
                }
            }
            self.modelsLoading = false
            self.refreshStorageStats()
        }
    }

    // MARK: Chats

    var currentChat: Chat? {
        guard let id = currentChatID else { return nil }
        return chats.first(where: { $0.id == id })
    }

    var buffyChat: Chat? {
        if let id = buffyChatID, let match = chats.first(where: { $0.cloudID == id }) { return match }
        return chats.first(where: { $0.mode == .buffy })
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
        } else if chat.mode == .buffy, buffyChatID == nil {
            loadBuffy(force: false)
        }
    }

    func openBuffy() {
        selectedMode = .buffy
        if let id = buffyChatID {
            let chat = ensureBuffyChat(id: id, info: buffyInfo)
            currentChatID = chat.id
            if let current = chats.first(where: { $0.id == chat.id }) {
                loadCloudTranscriptIfNeeded(cloudID: id, chat: current, force: false)
            }
            return
        }
        if let existing = chats.first(where: { $0.mode == .buffy }) {
            currentChatID = existing.id
            if let cloudID = existing.cloudID, let current = chats.first(where: { $0.id == existing.id }) {
                loadCloudTranscriptIfNeeded(cloudID: cloudID, chat: current, force: false)
            } else {
                loadBuffy(force: true)
            }
            return
        }
        let chat = Chat(mode: .buffy, title: "Buffy", modelID: defaultModel().key)
        chats.insert(chat, at: 0)
        currentChatID = chat.id
        loadBuffy(force: true)
    }

    func newChat(mode: ChatMode) {
        guard mode != .buffy else {
            openBuffy()
            return
        }
        selectedMode = mode
        if let empty = chats.first(where: { !$0.isCloud && $0.mode == mode && $0.messages.isEmpty }) {
            currentChatID = empty.id
            return
        }
        let chat = Chat(mode: mode, title: "", modelID: defaultModel().key)
        chats.insert(chat, at: 0)
        currentChatID = chat.id
    }

    func delete(chatID: UUID) {
        guard let chat = chats.first(where: { $0.id == chatID }), !chat.isCloud else { return }
        if streamingChatID == chatID { stop() }
        chats.removeAll { $0.id == chatID }
        if currentChatID == chatID { currentChatID = nil }
    }

    // MARK: Sending (cloud sends for every chat)

    func send(text: String) {
        guard user != nil, streamingChatID == nil else { return }
        let trimmed = text.trimmed
        guard !trimmed.isEmpty else { return }
        let chatID = ensureChatForSending()
        guard let index = chats.firstIndex(where: { $0.id == chatID }) else { return }
        if let last = chats[index].messages.last, last.role == .assistant, last.status == .failed || last.status == .stopped {
            chats[index].messages.removeLast()
        }
        let model = modelForChat(chats[index])
        chats[index].messages.append(ChatMessage(role: .user, text: trimmed))
        if chats[index].title.trimmed.isEmpty, chats[index].mode != .buffy {
            chats[index].title = Self.makeTitle(from: trimmed)
        }
        chats[index].modelID = model.key
        chats[index].updatedAt = Date()
        var placeholder = ChatMessage(role: .assistant, status: .streaming)
        placeholder.modelName = model.name
        chats[index].messages.append(placeholder)
        startCloudSend(chatID: chatID, prompt: trimmed, model: model)
    }

    func retry() {
        guard user != nil, streamingChatID == nil, let chatID = currentChatID,
              let index = chats.firstIndex(where: { $0.id == chatID }) else { return }
        guard let last = chats[index].messages.last, last.role == .assistant,
              last.status == .failed || last.status == .stopped else { return }
        chats[index].messages.removeLast()
        guard let userIndex = chats[index].messages.lastIndex(where: { $0.role == .user }) else {
            CloudCacheStore.save(chats)
            return
        }
        let prompt = chats[index].messages[userIndex].text
        guard !prompt.trimmed.isEmpty else { return }
        if userIndex < chats[index].messages.count - 1 {
            chats[index].messages.removeSubrange((userIndex + 1)...)
        }
        chats[index].messages.remove(at: userIndex)
        send(text: prompt)
    }

    func retryBuffy() {
        if let id = buffyChatID, let current = chats.first(where: { $0.cloudID == id }) {
            loadCloudTranscriptIfNeeded(cloudID: id, chat: current, force: true)
        } else {
            loadBuffy(force: true)
        }
    }

    func stop() {
        guard streamingChatID != nil else { return }
        let runID = activeRunID
        streamingTask?.cancel()
        if let runID = runID?.nilIfEmpty {
            let api = self.api
            Task.detached { await api.cancelRun(runID: runID) }
        }
    }

    private func ensureChatForSending() -> UUID {
        if let chat = currentChat {
            if chat.mode == .buffy, chat.isCloud, let id = buffyChatID, chat.cloudID != id {
                // Use the real Buffy thread id.
                if let index = chats.firstIndex(where: { $0.id == chat.id }) {
                    chats[index].cloudID = id
                }
            }
            return chat.id
        }
        if let empty = chats.first(where: { !$0.isCloud && $0.mode == selectedMode && $0.messages.isEmpty }) {
            currentChatID = empty.id
            return empty.id
        }
        let mode = selectedMode
        let chat = Chat(mode: mode, title: mode == .buffy ? "Buffy" : "", modelID: defaultModel().key)
        chats.insert(chat, at: 0)
        currentChatID = chat.id
        return chat.id
    }

    private func startCloudSend(chatID: UUID, prompt: String, model: ModelOption) {
        let api = self.api
        let startedAt = Date()
        streamStartedAt = startedAt
        isStreaming = true
        streamingChatID = chatID
        streamingTask = Task { [weak self] in
            guard let self else { return }
            let runIDValue = UUID().uuidString.lowercased()
            self.activeRunID = runIDValue
            do {
                guard let index = self.chats.firstIndex(where: { $0.id == chatID }) else {
                    throw APIError(status: 0, code: "chat_missing", message: "This chat is no longer available.")
                }
                let chat = self.chats[index]
                var workspaceID: String
                var existingChat = false
                if let cloudID = chat.cloudID?.nilIfEmpty {
                    workspaceID = cloudID
                    existingChat = true
                } else if chat.mode == .buffy {
                    let info: BuffyInfo
                    if let cachedID = self.buffyChatID?.trimmed.nilIfEmpty {
                        info = BuffyInfo(chatId: cachedID, started: self.buffyInfo?.started, onboarding: self.buffyInfo?.onboarding)
                    } else {
                        info = try await api.buffy(tz: TimeZone.current.identifier)
                    }
                    guard let buffyID = info.chatId?.trimmed.nilIfEmpty, Self.isValidBuffyID(buffyID) else {
                        throw APIError(status: 0, code: "buffy_unavailable", message: "Buffy is not available for this account right now.")
                    }
                    workspaceID = buffyID
                    self.applyBuffyInfo(info, fallbackID: buffyID)
                    _ = self.ensureBuffyChat(id: buffyID, info: info)
                    existingChat = true
                } else {
                    workspaceID = UUID().uuidString.lowercased()
                }

                // Reuse or release the session instance from the chat attachment.
                var projectID: String? = chat.cloudProjectID?.nilIfEmpty
                var instanceID = UUID().uuidString.lowercased()
                var releaseID: String?
                if existingChat {
                    if let attachment = try await api.cloudAttachment(chatID: workspaceID) {
                        if let chatProject = attachment.chat?.projectId?.nilIfEmpty { projectID = chatProject }
                        if attachment.chat?.resourceLimited == true {
                            throw APIError(status: 409, code: "resource_limited", message: "Your cloud environment has reached its resource limit. Open this chat in the Desktop app to continue locally.")
                        }
                        if let latest = attachment.chat?.latestRun, latest.isActive {
                            throw APIError(status: 409, code: "run_active", message: "This chat already has a response in progress. Wait for it to finish.")
                        }
                        if let oldInstance = attachment.instanceId?.trimmed.nilIfEmpty {
                            let sessionModel = attachment.session?.model?.trimmed.nilIfEmpty
                            let same = sessionModel == nil || Self.modelsMatch(sessionModel ?? "", model: model)
                            if same {
                                instanceID = oldInstance
                            } else {
                                releaseID = oldInstance
                            }
                        }
                    }
                }

                if Task.isCancelled {
                    try? await api.cancelRun(runID: runIDValue)
                    throw CancellationError()
                }

                let body = CloudSendBody(
                    gate: true,
                    run: CloudSendRun(
                        workspaceId: workspaceID,
                        runId: runIDValue,
                        instanceId: instanceID,
                        prompt: prompt,
                        model: model.wire,
                        agentMode: "build",
                        injectAgentsMd: true,
                        projectId: projectID
                    ),
                    admission: CloudSendAdmission(
                        wire: model.wire,
                        model: model.key,
                        attemptId: runIDValue,
                        walletLimit: 0,
                        catalog: model.catalog,
                        release: releaseID
                    )
                )
                let response = try await api.cloudSend(body)
                if Task.isCancelled {
                    try? await api.cancelRun(runID: runIDValue)
                    throw CancellationError()
                }
                if response.kind == "refused" {
                    let refusal = response.admission
                    throw APIError(
                        status: 0,
                        code: refusal?.status,
                        message: refusal?.userMessage ?? "Couldn't start this session. Try again or choose another model."
                    )
                }

                if let i = self.chats.firstIndex(where: { $0.id == chatID }) {
                    self.chats[i].cloudID = workspaceID
                    self.chats[i].modelID = model.key
                    if self.chats[i].title.trimmed.isEmpty, self.chats[i].mode == .buffy {
                        self.chats[i].title = "Buffy"
                    }
                    if let projectID, self.chats[i].cloudProjectID == nil {
                        self.chats[i].cloudProjectID = projectID
                    }
                    self.chats[i].updatedAt = Date()
                }
                CloudCacheStore.save(self.chats)
                self.refreshStorageStats()

                let accumulator = CloudRunAccumulator(prompt: prompt)
                self.updateLiveMessage(chatID: chatID, accumulator: accumulator, model: model, status: .streaming)
                await self.runStream(chatID: chatID, runID: runIDValue, initial: accumulator, model: model, startedAt: startedAt, api: api)
            } catch {
                let cancelled = Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled
                let emptyAccumulator = CloudRunAccumulator(prompt: prompt)
                if cancelled {
                    self.finishStream(chatID: chatID, accumulator: emptyAccumulator, stopped: true, errorText: nil, model: model, startedAt: startedAt)
                } else if let apiError = error as? APIError, apiError.status == 401 || apiError.status == 403 {
                    self.finishStream(chatID: chatID, accumulator: emptyAccumulator, stopped: false, errorText: "Your sign-in expired. Please sign in again.", model: model, startedAt: startedAt)
                    self.signOut(reason: "Your sign-in expired. Please sign in again.")
                } else {
                    self.finishStream(chatID: chatID, accumulator: emptyAccumulator, stopped: false, errorText: self.errorTextFor(error), model: model, startedAt: startedAt)
                }
            }
        }
    }

    private func runStream(chatID: UUID, runID: String, initial: CloudRunAccumulator, model: ModelOption, startedAt: Date, api: WebAPI) async {
        var accumulator = initial
        var lastStatus = "running"
        var pageError: String?
        var stopped = false
        var errorText: String?
        var authExpired = false
        do {
            let stream = api.runStreamPages(runID: runID, after: accumulator.lastEventID)
            for try await page in stream {
                if Task.isCancelled { break }
                accumulator.apply(page.events)
                lastStatus = page.status
                if let value = page.error?.trimmed.nilIfEmpty { pageError = value }
                updateLiveMessage(chatID: chatID, accumulator: accumulator, model: model, status: .streaming)
            }
            if Task.isCancelled {
                stopped = true
            } else if ["cancelled", "canceled", "stopped", "interrupted"].contains(lastStatus) {
                stopped = true
            } else if lastStatus == "failed" || lastStatus == "error" {
                errorText = pageError ?? accumulator.firstError ?? "This turn failed in Freebuff Cloud."
            } else if let value = pageError?.trimmed.nilIfEmpty, accumulator.displayText.trimmed.isEmpty {
                errorText = value
            } else if let value = accumulator.firstError?.trimmed.nilIfEmpty, lastStatus != "completed" {
                errorText = value
            }
        } catch {
            if Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled {
                stopped = true
            } else if let apiError = error as? APIError {
                if apiError.status == 401 || apiError.status == 403 {
                    authExpired = true
                    errorText = "Your sign-in expired. Please sign in again."
                } else {
                    errorText = apiError.errorDescription ?? apiError.message
                }
            } else {
                errorText = errorTextFor(error)
            }
        }
        finishStream(chatID: chatID, accumulator: accumulator, stopped: stopped, errorText: errorText, model: model, startedAt: startedAt)
        if authExpired {
            signOut(reason: "Your sign-in expired. Please sign in again.")
        }
    }

    private func attachStream(chatID: UUID, runID: String, accumulator: CloudRunAccumulator, model: ModelOption) {
        let api = self.api
        let startedAt = Date()
        streamStartedAt = startedAt
        isStreaming = true
        streamingChatID = chatID
        activeRunID = runID
        updateLiveMessage(chatID: chatID, accumulator: accumulator, model: model, status: .streaming)
        streamingTask = Task { [weak self] in
            guard let self else { return }
            await self.runStream(chatID: chatID, runID: runID, initial: accumulator, model: model, startedAt: startedAt, api: api)
        }
    }

    private func updateLiveMessage(chatID: UUID, accumulator: CloudRunAccumulator, model: ModelOption, status: ChatMessage.Status) {
        guard let index = chats.firstIndex(where: { $0.id == chatID }) else { return }
        let messageIndex: Int
        if let last = chats[index].messages.indices.last,
           chats[index].messages[last].role == .assistant,
           chats[index].messages[last].status == .streaming {
            messageIndex = last
        } else {
            var placeholder = ChatMessage(role: .assistant, status: .streaming)
            placeholder.modelName = model.name
            chats[index].messages.append(placeholder)
            messageIndex = chats[index].messages.count - 1
        }
        chats[index].messages[messageIndex].text = accumulator.displayText
        chats[index].messages[messageIndex].reasoning = accumulator.displayReasoning
        chats[index].messages[messageIndex].status = status
        if chats[index].messages[messageIndex].modelName == nil {
            chats[index].messages[messageIndex].modelName = model.name
        }
        let tools = CloudTranscript.uniqueTools(accumulator.toolNames)
        if !tools.isEmpty {
            let shown = tools.prefix(6).joined(separator: ", ")
            let more = tools.count > 6 ? " +\(tools.count - 6) more" : ""
            chats[index].messages[messageIndex].note = "Used \(tools.count) tool\(tools.count == 1 ? "" : "s"): \(shown)\(more)"
        }
    }

    private func finishStream(chatID: UUID, accumulator: CloudRunAccumulator, stopped: Bool, errorText: String?, model: ModelOption, startedAt: Date) {
        if let index = chats.firstIndex(where: { $0.id == chatID }) {
            let messageIndex: Int
            if let last = chats[index].messages.indices.last, chats[index].messages[last].role == .assistant {
                messageIndex = last
            } else {
                var placeholder = ChatMessage(role: .assistant, status: .streaming)
                placeholder.modelName = model.name
                chats[index].messages.append(placeholder)
                messageIndex = chats[index].messages.count - 1
            }
            var message = chats[index].messages[messageIndex]
            message.text = accumulator.displayText
            message.reasoning = accumulator.displayReasoning
            message.modelName = model.name
            if let errorText = errorText?.trimmed.nilIfEmpty {
                message.status = .failed
                message.errorText = errorText
            } else if stopped {
                message.status = .stopped
            } else {
                message.status = .done
                if message.text.trimmed.isEmpty && message.note == nil {
                    message.text = "This turn has no text reply."
                }
            }
            let tools = CloudTranscript.uniqueTools(accumulator.toolNames)
            if !tools.isEmpty {
                let shown = tools.prefix(6).joined(separator: ", ")
                let more = tools.count > 6 ? " +\(tools.count - 6) more" : ""
                message.note = "Used \(tools.count) tool\(tools.count == 1 ? "" : "s"): \(shown)\(more)"
            }
            message.duration = max(0, Date().timeIntervalSince(startedAt))
            chats[index].messages[messageIndex] = message
            chats[index].modelID = model.key
            chats[index].updatedAt = Date()
            chats[index].cloudUpdatedAt = Date()
        }
        isStreaming = false
        streamingChatID = nil
        streamingTask = nil
        activeRunID = nil
        CloudCacheStore.save(chats)
        refreshStorageStats()
        if errorText == nil, !stopped {
            notifyReplyFinished(chatID: chatID)
        }
    }

    private static func modelsMatch(_ raw: String, model: ModelOption) -> Bool {
        if raw == model.wire || raw == model.key { return true }
        if let resolved = ModelOption.resolve(raw, in: [model]) { return resolved.key == model.key }
        if let resolved = ModelOption.resolve(raw, in: ModelOption.fallback) {
            return resolved.key == model.key || resolved.wire == model.wire
        }
        return false
    }

    // MARK: Buffy (real freebuff.com thread)

    static func isValidBuffyID(_ id: String) -> Bool {
        guard !id.isEmpty, id.count <= 140 else { return false }
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")
        return id.allSatisfy { allowed.contains($0) }
    }

    private func applyBuffyInfo(_ info: BuffyInfo, fallbackID: String? = nil) {
        buffyInfo = info
        if let id = info.chatId?.trimmed.nilIfEmpty, Self.isValidBuffyID(id) {
            if let old = buffyChatID, old != id {
                chats.removeAll { $0.mode == .buffy && $0.cloudID == old }
                if let currentChatID, !chats.contains(where: { $0.id == currentChatID }) {
                    self.currentChatID = nil
                }
            }
            buffyChatID = id
            UserDefaults.standard.set(id, forKey: "buffyChatID")
        } else if buffyChatID == nil, let fallbackID = fallbackID, Self.isValidBuffyID(fallbackID) {
            buffyChatID = fallbackID
            UserDefaults.standard.set(fallbackID, forKey: "buffyChatID")
        }
    }

    private func ensureBuffyChat(id: String, info: BuffyInfo?) -> Chat {
        if let index = chats.firstIndex(where: { $0.cloudID == id }) {
            chats[index].mode = .buffy
            if chats[index].title.trimmed.isEmpty { chats[index].title = "Buffy" }
            return chats[index]
        }
        if let placeholder = chats.firstIndex(where: { $0.mode == .buffy && $0.cloudID == nil }) {
            chats[placeholder].cloudID = id
            chats[placeholder].title = "Buffy"
            if chats[placeholder].modelID.isEmpty { chats[placeholder].modelID = defaultModel().key }
            return chats[placeholder]
        }
        var chat = Chat(
            id: CloudIdentity.stableUUID(forCloudID: id),
            mode: .buffy,
            title: "Buffy",
            modelID: defaultModel().key,
            messages: [],
            createdAt: Date(),
            updatedAt: Date()
        )
        chat.cloudID = id
        chats.insert(chat, at: 0)
        return chat
    }

    func loadBuffy(force: Bool = false) {
        guard user != nil else { return }
        if buffyTask != nil { return }
        if !force, buffyInfo != nil, buffyChatID != nil { return }
        buffyLoading = true
        buffyError = nil
        let api = self.api
        let tz = TimeZone.current.identifier
        buffyTask = Task { [weak self] in
            guard let self else { return }
            do {
                let info = try await api.buffy(tz: tz)
                if Task.isCancelled { return }
                self.applyBuffyInfo(info)
                if let id = info.chatId?.trimmed.nilIfEmpty, Self.isValidBuffyID(id) {
                    let chat = self.ensureBuffyChat(id: id, info: info)
                    if self.currentChatID == nil {
                        self.currentChatID = chat.id
                        self.selectedMode = .buffy
                    }
                    if self.currentChatID == chat.id, let current = self.chats.first(where: { $0.id == chat.id }) {
                        self.loadCloudTranscriptIfNeeded(cloudID: id, chat: current, force: false)
                    }
                } else {
                    self.buffyError = "Buffy is not available for this account right now."
                }
            } catch {
                if Task.isCancelled { return }
                if let apiError = error as? APIError, apiError.status == 401 {
                    self.buffyError = "Sign in again to open Buffy."
                } else {
                    self.buffyError = self.errorTextFor(error)
                }
            }
            self.buffyLoading = false
            self.buffyTask = nil
        }
    }

    var buffySubtitle: String {
        if let chat = buffyChat, streamingChatID == chat.id { return "Replying…" }
        if buffyLoading && buffyChatID == nil { return "Loading…" }
        if let error = buffyError?.trimmed.nilIfEmpty, buffyChatID == nil { return error }
        if let chat = buffyChat, !chat.messages.isEmpty {
            let when = TimeText.relative(chat.updatedAt)
            return when.isEmpty ? "Message Buffy" : "Message Buffy · \(when)"
        }
        return "Message Buffy"
    }

    // MARK: Cloud chat list

    var hasCloudChats: Bool {
        chats.contains(where: { $0.isCloud && $0.mode != .buffy })
    }

    func isCloudChatLoading(_ chat: Chat) -> Bool {
        guard let cloudID = chat.cloudID else { return false }
        return cloudLoadingChatIDs.contains(cloudID)
    }

    func cloudChatError(for chat: Chat) -> String? {
        guard let cloudID = chat.cloudID else { return nil }
        return cloudChatErrors[cloudID]
    }

    /// Loads the chat list, models and Buffy state when they are missing or stale.
    func refreshCloudIfStale() {
        refreshCloud(force: false)
        loadModels(force: false)
        loadBuffy(force: false)
    }

    func refreshCloud(force: Bool) {
        guard user != nil else { return }
        if cloudRefreshTask != nil { return }
        if !force, let last = cloudLastRefresh, Date().timeIntervalSince(last) < Self.cloudFreshSeconds { return }
        cloudLoading = true
        cloudError = nil
        let api = self.api
        cloudRefreshTask = Task { [weak self] in
            guard let self else { return }
            do {
                let projects = try await api.cloudProjects()
                let summaries = try await api.cloudChats()
                if Task.isCancelled { return }
                self.applyCloud(summaries: summaries, projects: projects)
                self.cloudLastRefresh = Date()
            } catch {
                if Task.isCancelled { return }
                if let apiError = error as? APIError, apiError.status == 401 {
                    self.cloudError = "Your sign-in is not valid. Sign out and sign in again."
                } else {
                    self.cloudError = self.errorTextFor(error)
                }
            }
            self.cloudLoading = false
            self.cloudRefreshTask = nil
        }
    }

    private func cloudMode(for summary: CloudChatSummary, projectModes: [String: String], existing: Chat?, projectID: String?) -> ChatMode {
        if summary.buffy { return .buffy }
        if summary.hasDeviceExecution { return .code }
        if let projectID {
            if let projectMode = projectModes[projectID] {
                return projectMode == "chat" ? .chat : .code
            }
        }
        if let existing, existing.cloudProjectID == projectID, existing.mode != .buffy {
            return existing.mode
        }
        guard projectID != nil else { return .chat }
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
        var kept: [Chat] = []
        for chat in chats {
            if let cloudID = chat.cloudID, cloudID != buffyChatID {
                existingByCloudID[cloudID] = chat
            } else {
                kept.append(chat)
            }
        }

        var cloudChats: [Chat] = []
        var seen = Set<String>()
        for summary in summaries {
            guard !summary.id.isEmpty, !seen.contains(summary.id) else { continue }
            if summary.buffy { continue }
            if summary.id == buffyChatID { continue }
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
            let summaryUpdated = CloudDates.parse(summary.updatedAt)
            let summaryModel = summary.latestRun?.model?.trimmed.nilIfEmpty ?? ""
            var modelID = summaryModel
            if let existing, !existing.modelID.isEmpty, existing.cloudUpdatedAt == summaryUpdated {
                // No new activity since the user picked a model in this chat.
                modelID = existing.modelID
            }
            if modelID.isEmpty { modelID = existing?.modelID ?? defaultModel().key }

            var chat = existing ?? Chat(
                id: CloudIdentity.stableUUID(forCloudID: summary.id),
                mode: mode,
                title: summary.title.trimmed,
                modelID: modelID,
                messages: [],
                createdAt: CloudDates.parse(summary.latestRun?.createdAt) ?? updated,
                updatedAt: updated
            )
            chat.mode = mode == .buffy ? .chat : mode
            if !summary.title.trimmed.isEmpty { chat.title = summary.title.trimmed }
            chat.modelID = modelID
            chat.updatedAt = updated
            chat.cloudID = summary.id
            chat.cloudProjectID = projectID
            chat.projectName = projectName
            chat.cloudSharedBy = summary.sharedBy?.displayName
            chat.cloudHasDeviceExecution = summary.hasDeviceExecution
            chat.cloudUpdatedAt = summaryUpdated
            chat.isPinned = summary.pinnedAt?.nilIfEmpty != nil
            cloudChats.append(chat)
        }

        chats = cloudChats + kept
        if let currentChatID, !chats.contains(where: { $0.id == currentChatID }) {
            self.currentChatID = nil
        }
        CloudCacheStore.save(chats)
        refreshStorageStats()
    }

    private func transcriptSignature(_ chat: Chat) -> String {
        let stamp = chat.cloudUpdatedAt.map { String(Int($0.timeIntervalSince1970)) } ?? "0"
        return "\(stamp)|\(chat.modelID)|\(chat.title)"
    }

    /// Loads one Cloud chat with its runs and events, then builds the
    /// transcript. Uses the cached messages when they are fresh.
    func loadCloudTranscriptIfNeeded(cloudID: String, chat: Chat, force: Bool) {
        guard user != nil else { return }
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
        let api = self.api
        let isBuffyChat = chat.mode == .buffy
        let tz = TimeZone.current.identifier
        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let detail = try await api.cloudChat(id: cloudID)
                var runs = try await api.cloudRuns(chatID: cloudID)
                if isBuffyChat, runs.isEmpty, self.buffyInfo?.onboarding?.stage == "greeting", !self.greetedBuffyIDs.contains(cloudID) {
                    self.greetedBuffyIDs.insert(cloudID)
                    do {
                        let greetInfo = try await api.greetBuffy(tz: tz)
                        if Task.isCancelled { return }
                        self.applyBuffyInfo(greetInfo, fallbackID: cloudID)
                        runs = try await api.cloudRuns(chatID: cloudID)
                    } catch {
                        self.greetedBuffyIDs.remove(cloudID)
                        if Task.isCancelled { return }
                        // Keep going with whatever runs exist.
                    }
                }
                let result = try await self.loadCloudTurns(api: api, runs: runs)
                if Task.isCancelled { return }
                self.applyCloudTranscript(cloudID: cloudID, detail: detail, turns: result.turns, activeSeed: result.activeSeed)
            } catch {
                if Task.isCancelled { return }
                if let apiError = error as? APIError, apiError.status == 401 {
                    self.cloudChatErrors[cloudID] = "Your sign-in is not valid. Sign out and sign in again."
                } else {
                    self.cloudChatErrors[cloudID] = self.errorTextFor(error)
                }
            }
            self.cloudLoadingChatIDs.remove(cloudID)
            self.cloudTranscriptTasks[cloudID] = nil
        }
        cloudTranscriptTasks[cloudID] = task
    }

    func reloadCloudTranscript() {
        if let current = currentChat, let cloudID = current.cloudID {
            cloudTranscriptLoaded[cloudID] = nil
            loadCloudTranscriptIfNeeded(cloudID: cloudID, chat: current, force: true)
        } else if currentChat?.mode == .buffy {
            loadBuffy(force: true)
        }
    }

    /// Fetches events for every run, a few runs at a time, and builds turns.
    private func loadCloudTurns(api: WebAPI, runs: [CloudRun]) async throws -> (turns: [CloudTurn], activeSeed: ActiveRunSeed?) {
        let ordered = runs.filter { !$0.id.isEmpty }.sorted { lhs, rhs in
            let left = lhs.startDate ?? .distantPast
            let right = rhs.startDate ?? .distantPast
            if left != right { return left < right }
            return lhs.id < rhs.id
        }
        guard !ordered.isEmpty else { return ([], nil) }

        var eventsByRun: [String: [CloudEvent]] = [:]
        var turnsByRun: [String: CloudTurn] = [:]
        try await withThrowingTaskGroup(of: (String, [CloudEvent], CloudTurn?).self) { group in
            var nextIndex = 0
            let limit = 4
            while nextIndex < limit && nextIndex < ordered.count {
                let run = ordered[nextIndex]
                nextIndex += 1
                group.addTask {
                    let events = try await api.cloudEvents(runID: run.id)
                    return (run.id, events, CloudTranscript.build(run: run, events: events))
                }
            }
            while let (runID, events, turn) = try await group.next() {
                eventsByRun[runID] = events
                if let turn { turnsByRun[runID] = turn }
                if nextIndex < ordered.count {
                    let run = ordered[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        let events = try await api.cloudEvents(runID: run.id)
                        return (run.id, events, CloudTranscript.build(run: run, events: events))
                    }
                }
            }
        }
        var turns: [CloudTurn] = []
        for run in ordered {
            if let turn = turnsByRun[run.id] { turns.append(turn) }
        }
        var seed: ActiveRunSeed?
        if let lastRun = ordered.last, lastRun.isActive, let turn = turnsByRun[lastRun.id] {
            var accumulator = CloudRunAccumulator(prompt: turn.userText)
            accumulator.apply(eventsByRun[lastRun.id] ?? [])
            seed = ActiveRunSeed(run: lastRun, accumulator: accumulator)
        }
        return (turns, seed)
    }

    private func applyCloudTranscript(cloudID: String, detail: CloudChatSummary, turns: [CloudTurn], activeSeed: ActiveRunSeed?) {
        guard let index = chats.firstIndex(where: { $0.cloudID == cloudID }) else { return }
        if streamingChatID == chats[index].id { return }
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
        if chats[index].modelID.isEmpty, let model = detail.latestRun?.model?.trimmed.nilIfEmpty {
            chats[index].modelID = model
        }
        let signature = transcriptSignature(chats[index])
        cloudTranscriptLoaded[cloudID] = LoadedTranscript(signature: signature, at: Date())
        CloudCacheStore.save(chats)
        refreshStorageStats()

        if let seed = activeSeed, let chat = chats.first(where: { $0.cloudID == cloudID }) {
            if streamingChatID == nil {
                attachStream(chatID: chat.id, runID: seed.run.id, accumulator: seed.accumulator, model: modelForChat(chat))
            } else if let i = chats.firstIndex(where: { $0.id == chat.id }),
                      let lastIndex = chats[i].messages.indices.last,
                      chats[i].messages[lastIndex].status == .streaming {
                chats[i].messages[lastIndex].status = .done
                chats[i].messages[lastIndex].text = "Still running in Freebuff Cloud. Tap reload when it finishes."
            }
        }
    }

    // MARK: Usage (Settings)

    func loadUsage(force: Bool) {
        guard user != nil else { return }
        if usageLoading { return }
        if !force, let last = usageLastLoaded, Date().timeIntervalSince(last) < 30, usageStatus != nil || usageSummary != nil {
            return
        }
        usageLoading = true
        usageError = nil
        let api = self.api
        usageTask = Task { [weak self] in
            guard let self else { return }
            var firstError: String?
            var sawAny = false
            do {
                self.usageStatus = try await api.freebuffSession()
                sawAny = true
            } catch {
                if Task.isCancelled { return }
                if let apiError = error as? APIError, apiError.status == 401 {
                    firstError = "Sign in again to load usage."
                } else {
                    firstError = self.errorTextFor(error)
                }
            }
            do {
                self.usageSummary = try await api.usageSummary()
                sawAny = true
            } catch {
                if Task.isCancelled { return }
                if firstError == nil {
                    if let apiError = error as? APIError, apiError.status == 401 {
                        firstError = "Sign in again to load usage."
                    } else {
                        firstError = self.errorTextFor(error)
                    }
                }
            }
            self.usageError = sawAny ? nil : firstError
            if sawAny { self.usageLastLoaded = Date() }
            self.usageLoading = false
            self.usageTask = nil
        }
    }

    // MARK: Notifications (local reply alerts)

    func refreshNotificationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self else { return }
                if settings.authorizationStatus == .denied {
                    self.notificationsDenied = true
                    self.replyAlertsEnabled = false
                } else {
                    self.notificationsDenied = false
                }
            }
        }
    }

    func setReplyAlerts(_ enabled: Bool) {
        if !enabled {
            replyAlertsEnabled = false
            return
        }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.replyAlertsEnabled = granted
                self.notificationsDenied = !granted
            }
        }
    }

    private func notifyReplyFinished(chatID: UUID) {
        guard replyAlertsEnabled else { return }
        guard UIApplication.shared.applicationState != .active else { return }
        guard let chat = chats.first(where: { $0.id == chatID }) else { return }
        let content = UNMutableNotificationContent()
        content.title = chat.mode == .buffy ? "Buffy replied" : (chat.title.isEmpty ? "Freebuff replied" : chat.title)
        let preview = chat.messages.last(where: { $0.role == .assistant })?.text.trimmed ?? ""
        content.body = preview.isEmpty ? "Your reply is ready." : String(preview.prefix(140))
        content.sound = .default
        let request = UNNotificationRequest(identifier: "reply-\(UUID().uuidString)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    // MARK: Storage (Settings)

    func refreshStorageStats() {
        storageBytes = CloudCacheStore.cacheBytes()
        storageChatCount = CloudCacheStore.cachedChatCount()
    }

    func clearCachedChats() {
        let current = currentChatID
        let activeStream = streamingChatID
        for index in chats.indices where chats[index].isCloud && chats[index].id != current && chats[index].id != activeStream {
            chats[index].messages = []
        }
        cloudTranscriptLoaded = [:]
        CloudCacheStore.clearChats()
        CloudCacheStore.save(chats)
        refreshStorageStats()
    }

    func clearModelCache() {
        CloudCacheStore.clearModels()
        refreshStorageStats()
    }

    // MARK: Helpers

    private static func makeTitle(from text: String) -> String {
        let flat = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        if flat.count <= 48 { return flat }
        return String(flat.prefix(48)).trimmed + "…"
    }

    private func errorTextFor(_ error: Error) -> String {
        if let apiError = error as? APIError {
            if apiError.status > 0, let description = apiError.errorDescription {
                return description
            }
            return apiError.message
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed:
                return "Couldn't reach Freebuff. Check your connection and try again."
            case .timedOut:
                return "Freebuff took too long to answer. Try again."
            case .cancelled:
                return "Stopped."
            default:
                return "Couldn't reach Freebuff. Check your connection and try again."
            }
        }
        if let localized = error as? LocalizedError, let description = localized.errorDescription, !description.isEmpty {
            return description
        }
        return error.localizedDescription
    }
}

/// Removes the v2 local-only chat file (old local Buffy and CLI chats are
/// replaced by the real freebuff.com cloud chats).
enum LocalChatStore {
    private static func fileURL() -> URL? {
        guard let base = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false) else {
            return nil
        }
        return base.appendingPathComponent("FreebuffLiteNative").appendingPathComponent("chats.json")
    }

    static func clear() {
        guard let url = fileURL() else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
