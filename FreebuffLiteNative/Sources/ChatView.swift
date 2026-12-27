import SwiftUI
import UIKit

/// The chat workspace: top bar with menu, title and model chip; scrolling
/// messages; and the composer with send / stop. Every chat (cloud chats,
/// new chats and Buffy) sends through the freebuff.com cloud send/stream API.
struct ChatScreen: View {
    @EnvironmentObject private var app: AppModel
    @Binding var drawerOpen: Bool

    @State private var draft = ""
    @State private var showModelPicker = false
    @State private var autoScroll = true
    @FocusState private var composerFocused: Bool

    private let bottomID = "chat-bottom"

    private var chat: Chat? { app.currentChat }

    private var isStreamingThisChat: Bool {
        guard let chat else { return false }
        return app.streamingChatID == chat.id
    }

    private var isLoadingChat: Bool {
        guard let chat else { return false }
        if chat.isCloud, app.isCloudChatLoading(chat), chat.messages.isEmpty { return true }
        if chat.mode == .buffy, chat.cloudID == nil, app.buffyLoading, chat.messages.isEmpty { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().overlay(Theme.border.opacity(0.7))
            messagesArea
            bottomBar
        }
        .background(Theme.bg.ignoresSafeArea())
        .simultaneousGesture(edgeSwipe)
        .sheet(isPresented: $showModelPicker) {
            ModelPickerView()
                .environmentObject(app)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                openDrawer()
            } label: {
                MenuGlyph()
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open menu")

            Spacer(minLength: 4)

            VStack(spacing: 1) {
                Text(topTitle)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Button {
                    composerFocused = false
                    showModelPicker = true
                } label: {
                    HStack(spacing: 4) {
                        Text(app.activeModel.name)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.surfaceAlt.opacity(0.7)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Model: \(app.activeModel.name). Change model")
            }

            Spacer(minLength: 4)

            HStack(spacing: 2) {
                if let chat, chat.isCloud, !isStreamingThisChat {
                    Button {
                        app.reloadCloudTranscript()
                    } label: {
                        Group {
                            if app.isCloudChatLoading(chat) {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(Theme.textPrimary)
                            }
                        }
                        .frame(width: 36, height: 40)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(app.isCloudChatLoading(chat))
                    .accessibilityLabel("Reload chat")
                }
                Button {
                    composerFocused = false
                    app.newChat(mode: chat?.mode ?? app.selectedMode)
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 38, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New chat")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.bg)
    }

    private var topTitle: String {
        if let chat {
            if chat.mode == .buffy { return "Buffy" }
            if !chat.title.isEmpty { return chat.title }
            if chat.isCloud { return "Cloud chat" }
        }
        switch chat?.mode ?? app.selectedMode {
        case .buffy: return "Buffy"
        case .code: return "Code"
        case .chat: return "Chat"
        }
    }

    private func openDrawer() {
        composerFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        drawerOpen = true
    }

    private var edgeSwipe: some Gesture {
        DragGesture(minimumDistance: 24, coordinateSpace: .local)
            .onEnded { value in
                guard !drawerOpen else { return }
                if value.startLocation.x < 28,
                   value.translation.width > 70,
                   abs(value.translation.height) < 90 {
                    composerFocused = false
                    drawerOpen = true
                }
            }
    }

    // MARK: Messages

    private var scrollTick: Int {
        guard let chat else { return 0 }
        var value = chat.messages.count &* 1_000_003
        if let last = chat.messages.last {
            value = value &+ last.text.count &* 31 &+ last.reasoning.count &+ statusTick(last.status)
        }
        if chat.isCloud {
            value = value &+ (app.isCloudChatLoading(chat) ? 3 : 0) &+ (app.cloudChatError(for: chat)?.count ?? 0)
        }
        if chat.mode == .buffy {
            value = value &+ (app.buffyLoading ? 5 : 0) &+ (app.buffyError?.count ?? 0)
        }
        return value
    }

    private func statusTick(_ status: ChatMessage.Status) -> Int {
        switch status {
        case .streaming: return 0
        case .done: return 7
        case .failed: return 13
        case .stopped: return 17
        }
    }

    private var messagesArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if let chat {
                        chatContent(chat)
                    } else {
                        emptyChat
                    }
                    Color.clear
                        .frame(height: 1)
                        .id(bottomID)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 12)
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .simultaneousGesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .local)
                    .onChanged { value in
                        if value.translation.height > 14 {
                            autoScroll = false
                        } else if value.translation.height < -14 {
                            autoScroll = true
                        }
                    }
            )
            .onAppear {
                DispatchQueue.main.async {
                    proxy.scrollTo(bottomID, anchor: .bottom)
                }
            }
            .onChange(of: chat?.id) { _, _ in
                autoScroll = true
                draft = ""
                DispatchQueue.main.async {
                    proxy.scrollTo(bottomID, anchor: .bottom)
                }
            }
            .onChange(of: scrollTick) { _, _ in
                if autoScroll {
                    proxy.scrollTo(bottomID, anchor: .bottom)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if !autoScroll, let chat, !chat.messages.isEmpty {
                    Button {
                        autoScroll = true
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo(bottomID, anchor: .bottom)
                        }
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Theme.surface))
                            .overlay(Circle().stroke(Theme.border, lineWidth: 1))
                            .shadow(color: Color.black.opacity(0.12), radius: 6, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 16)
                    .padding(.bottom, 10)
                    .accessibilityLabel("Scroll to the latest message")
                }
            }
        }
    }

    private var emptyChat: some View {
        EmptyChatView(onPickModel: {
            composerFocused = false
            showModelPicker = true
        })
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func chatContent(_ chat: Chat) -> some View {
        if chat.mode == .buffy, chat.cloudID == nil, chat.messages.isEmpty {
            if app.buffyLoading {
                loadingState("Loading Buffy…")
            } else if let error = app.buffyError {
                errorBox("Could not load Buffy — \(error)", retry: { app.retryBuffy() })
            } else {
                emptyChat
            }
        } else if chat.isCloud, chat.messages.isEmpty {
            if app.isCloudChatLoading(chat) {
                loadingState("Loading chat…")
            } else if let error = app.cloudChatError(for: chat) {
                errorBox("Could not load this chat — \(error)", retry: { app.reloadCloudTranscript() })
            } else {
                emptyChat
            }
        } else if chat.messages.isEmpty {
            emptyChat
        } else {
            if let error = app.cloudChatError(for: chat) {
                errorBox("Could not load this chat — \(error)", retry: { app.reloadCloudTranscript() })
            }
            ForEach(chat.messages) { message in
                messageView(message, isLast: message.id == chat.messages.last?.id)
            }
        }
    }

    private func loadingState(_ text: String) -> some View {
        VStack(spacing: 10) {
            ProgressView()
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private func errorBox(_ text: String, retry: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Theme.danger)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Button(action: retry) {
                Text("Try again")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.danger)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.danger.opacity(0.14)))
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.dangerBg)
        )
    }

    @ViewBuilder
    private func messageView(_ message: ChatMessage, isLast: Bool) -> some View {
        switch message.role {
        case .user:
            UserMessageView(message: message)
        case .assistant:
            AssistantMessageView(message: message, isLast: isLast, onRetry: { app.retry() })
        }
    }

    // MARK: Bottom bar and composer

    private var bottomBar: some View {
        composer
    }

    private var composerPlaceholder: String {
        switch chat?.mode ?? app.selectedMode {
        case .buffy: return "Message Buffy"
        case .code: return "Ask Freebuff"
        case .chat: return "Ask anything"
        }
    }

    private var canSend: Bool {
        !draft.trimmed.isEmpty && app.streamingChatID == nil && !isLoadingChat
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(composerPlaceholder, text: $draft, axis: .vertical)
                .font(.system(size: 16.5))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1...6)
                .focused($composerFocused)
                .padding(.leading, 16)
                .padding(.vertical, 11)
                .disabled(isStreamingThisChat)

            if isStreamingThisChat {
                Button {
                    app.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 36, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Theme.textPrimary)
                        )
                }
                .buttonStyle(.plain)
                .padding(.trailing, 7)
                .padding(.bottom, 7)
                .accessibilityLabel("Stop reply")
            } else {
                Button {
                    sendDraft()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 36, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(canSend ? Theme.accent : Theme.accent.opacity(0.35))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .padding(.trailing, 7)
                .padding(.bottom, 7)
                .accessibilityLabel("Send message")
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 3)
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(Theme.bg)
    }

    private func sendDraft() {
        let text = draft
        guard !text.trimmed.isEmpty, app.streamingChatID == nil, !isLoadingChat else { return }
        draft = ""
        autoScroll = true
        composerFocused = false
        app.send(text: text)
    }
}

// MARK: - Empty state

struct EmptyChatView: View {
    @EnvironmentObject private var app: AppModel
    let onPickModel: () -> Void

    private var mode: ChatMode {
        app.currentChat?.mode ?? app.selectedMode
    }

    var body: some View {
        VStack(spacing: 12) {
            MascotView(scale: 1.0)
                .padding(.top, 26)
            Text(mode.emptyTitle)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
            Button(action: onPickModel) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11, weight: .semibold))
                    Text(app.activeModel.name)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                }
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Capsule().fill(Theme.surface))
                .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Model: \(app.activeModel.name). Change model")
            Text(mode.emptySubtitle)
                .font(.system(size: 14))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
                .padding(.top, 2)
        }
        .padding(.bottom, 30)
    }
}

// MARK: - Message rows

struct UserMessageView: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            Spacer(minLength: 48)
            Text(message.text)
                .font(.system(size: 16.5))
                .foregroundStyle(Theme.textPrimary)
                .lineSpacing(3)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Theme.userBubble)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Theme.userBubbleBorder, lineWidth: 1)
                )
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

struct AssistantMessageView: View {
    let message: ChatMessage
    let isLast: Bool
    let onRetry: () -> Void

    @State private var showReasoning = false
    @State private var copied = false

    private var isStreaming: Bool {
        message.status == .streaming
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                BrandMark(size: 20)
                statusLabel
                if !message.reasoning.isEmpty {
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) { showReasoning.toggle() }
                    } label: {
                        Image(systemName: showReasoning ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showReasoning ? "Hide thinking" : "Show thinking")
                }
                Spacer(minLength: 0)
            }

            if showReasoning && !message.reasoning.isEmpty {
                Text(message.reasoning)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Theme.textSecondary)
                    .lineSpacing(3)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Theme.surfaceAlt)
                    )
                    .textSelection(.enabled)
            }

            if !message.text.isEmpty {
                MarkdownView(text: message.text)
            }

            if let note = message.note?.trimmed, !note.isEmpty {
                Text(note)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if isStreaming && message.text.isEmpty && message.reasoning.isEmpty {
                TypingDots()
                    .padding(.vertical, 4)
            }

            if message.status == .stopped {
                Text(message.text.isEmpty ? "Stopped." : "Stopped. The reply above is incomplete.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textSecondary)
            }

            if let errorText = message.errorText, !errorText.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(errorText)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(Theme.danger)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                    if isLast {
                        Button(action: onRetry) {
                            Text("Try again")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.danger)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Theme.danger.opacity(0.14)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.dangerBg)
                )
            }

            if !isStreaming && message.status != .failed && !message.text.isEmpty {
                HStack(spacing: 14) {
                    Button {
                        UIPasteboard.general.string = message.text
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 11, weight: .medium))
                            Text(copied ? "Copied" : "Copy")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 0)
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var statusLabel: some View {
        if isStreaming {
            Text(message.text.isEmpty && message.reasoning.isEmpty ? "Thinking…" : "Writing…")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
        } else if message.status == .failed {
            Text("Reply failed")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
        } else if message.status == .stopped {
            Text("Stopped")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        } else if let duration = message.duration, duration >= 1 {
            Text("Worked for \(durationLabel)")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        } else if let model = message.modelName?.trimmed.nilIfEmpty {
            Text(ModelOption.displayName(for: model) ?? model)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        } else {
            Text("Replied")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var durationLabel: String {
        let total = max(1, Int((message.duration ?? 0).rounded()))
        if total < 60 { return "\(total)s" }
        let minutes = total / 60
        let seconds = total % 60
        if minutes >= 60 {
            return "\(minutes / 60)h \(minutes % 60)m"
        }
        return seconds == 0 ? "\(minutes)m" : "\(minutes)m \(seconds)s"
    }
}

// MARK: - Model picker

struct ModelPickerView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Choose a model")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Open models from your freebuff.com account.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 8)
                Button {
                    app.loadModels(force: true)
                } label: {
                    Group {
                        if app.modelsLoading {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Theme.surfaceAlt))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(app.modelsLoading)
                .accessibilityLabel("Refresh models")
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 12)

            if app.modelsLoading && app.models.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("Loading models…")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        if let error = app.modelsError {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Could not refresh models — \(error)")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(Theme.danger)
                                    .fixedSize(horizontal: false, vertical: true)
                                if app.models == ModelOption.fallback {
                                    Text("Showing built-in models until the list loads.")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Theme.textSecondary)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.dangerBg))
                        }
                        ForEach(app.models) { model in
                            modelRow(model)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 18)
                }
            }

            Text("The list comes from freebuff.com. Locked and coming-soon models are hidden. If a model is busy or limited, Freebuff says so when you send.")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 14)
        }
        .background(Theme.bg.ignoresSafeArea())
        .task {
            app.loadModels(force: false)
        }
    }

    private func modelRow(_ model: ModelOption) -> some View {
        let selected = app.activeModel.id == model.id
        return Button {
            app.selectModel(model.id)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(model.name)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                        if model.premium {
                            Text("HOURS")
                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                .kerning(0.6)
                                .foregroundStyle(Theme.textSecondary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Theme.surfaceAlt))
                        }
                    }
                    if !model.tagline.isEmpty {
                        Text(model.tagline)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(2)
                    }
                    Text(model.wire)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary.opacity(0.75))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? Theme.accent.opacity(0.55) : Theme.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
