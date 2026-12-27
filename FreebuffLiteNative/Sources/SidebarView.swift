import SwiftUI

/// Slide-in sidebar: the real Buffy thread first, then Code and Chat sections
/// with their cloud chat lists, then the signed-in account.
struct SidebarView: View {
    @EnvironmentObject private var app: AppModel
    let close: () -> Void
    @State private var confirmSignOut = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    cloudStatusBlock
                    buffyRow

                    sectionHeader("Code", mode: .code)
                    chatRows(for: .code)

                    sectionHeader("Chat", mode: .chat)
                    chatRows(for: .chat)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 16)
            }

            Divider().overlay(Theme.border)
            accountBar
        }
        .background(Theme.surface.ignoresSafeArea())
        .task { app.refreshCloudIfStale() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            BrandMark(size: 30)
            Text("Freebuff")
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
            Text("LITE")
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .kerning(0.8)
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Theme.accentSoft))
            Spacer(minLength: 0)
            Button {
                close()
                app.showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Theme.surfaceAlt))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            Button {
                app.refreshCloud(force: true)
                app.loadBuffy(force: true)
                app.loadModels(force: true)
            } label: {
                Group {
                    if app.cloudLoading {
                        ProgressView()
                            .controlSize(.mini)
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
            .disabled(app.cloudLoading)
            .accessibilityLabel("Refresh chats")
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
    }

    /// Loading and error state for the cloud chat list.
    @ViewBuilder
    private var cloudStatusBlock: some View {
        if app.cloudLoading && !app.hasCloudChats {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.mini)
                Text("Loading chats…")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        if let error = app.cloudError {
            VStack(alignment: .leading, spacing: 5) {
                Text("Chats: \(error)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.danger)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                Button {
                    app.refreshCloud(force: true)
                } label: {
                    Text("Try again")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.danger)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.danger.opacity(0.14)))
                }
                .buttonStyle(.plain)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.dangerBg)
            )
            .padding(.bottom, 4)
        }
    }

    private var buffyRow: some View {
        let active = app.currentChat?.mode == .buffy
        return Button {
            app.openBuffy()
            close()
        } label: {
            HStack(spacing: 11) {
                MascotView(scale: 0.30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Buffy")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text(app.buffySubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(app.buffyError != nil && app.buffyChatID == nil ? Theme.danger : Theme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if app.buffyLoading && app.buffyChatID == nil {
                    ProgressView()
                        .controlSize(.mini)
                } else if app.streamingChatID != nil, app.currentChat?.mode == .buffy {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(active ? Theme.accentSoft : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func sectionHeader(_ title: String, mode: ChatMode) -> some View {
        HStack(spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .kerning(1.1)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 0)
            Button {
                app.newChat(mode: mode)
                close()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Theme.surfaceAlt))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("New \(title) chat")
        }
        .padding(.horizontal, 10)
        .padding(.top, 16)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private func chatRows(for mode: ChatMode) -> some View {
        if app.chats(in: mode).isEmpty {
            Text("No chats yet")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textSecondary.opacity(0.8))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
        } else {
            ForEach(app.chats(in: mode)) { chat in
                chatRow(chat)
            }
        }
    }

    private func chatRow(_ chat: Chat) -> some View {
        let selected = app.currentChatID == chat.id
        let isReplying = app.streamingChatID == chat.id
        let subtitle: String? = isReplying ? "Replying…" : cloudSubtitle(for: chat)
        return Button {
            app.select(chat: chat)
            close()
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(rowTitle(for: chat))
                        .font(.system(size: 14.5, weight: selected ? .semibold : .regular))
                        .foregroundStyle(rowTitle(for: chat) == "New chat" ? Theme.textSecondary : Theme.textPrimary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(isReplying ? Theme.accent : Theme.textSecondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if chat.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary.opacity(0.8))
                        .rotationEffect(.degrees(45))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(selected ? Theme.accentSoft : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if !chat.isCloud {
                Button(role: .destructive) {
                    app.delete(chatID: chat.id)
                } label: {
                    Label("Delete chat", systemImage: "trash")
                }
            }
        }
    }

    private func rowTitle(for chat: Chat) -> String {
        if !chat.title.isEmpty { return chat.title }
        return chat.isCloud ? "Cloud chat" : "New chat"
    }

    /// Cloud rows show the project (or who shared the chat) and the time of
    /// the last activity, like the official app.
    private func cloudSubtitle(for chat: Chat) -> String? {
        guard chat.isCloud else { return nil }
        var parts: [String] = []
        if let shared = chat.cloudSharedBy?.nilIfEmpty {
            parts.append("Shared by \(shared)")
        } else if let project = chat.projectName?.nilIfEmpty {
            parts.append(project)
        }
        let when = TimeText.relative(chat.updatedAt)
        if !when.isEmpty { parts.append(when) }
        return parts.isEmpty ? "Cloud" : parts.joined(separator: " · ")
    }

    private var accountBar: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Theme.accentSoft)
                .frame(width: 34, height: 34)
                .overlay(
                    Text(app.user?.initial ?? "F")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.accent)
                )
            VStack(alignment: .leading, spacing: 1) {
                Text(app.user?.displayName ?? "Signed in")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                if let email = app.user?.email, !email.isEmpty {
                    Text(email)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Button {
                confirmSignOut = true
            } label: {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Sign out")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .confirmationDialog("Sign out of Freebuff Lite?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Sign out", role: .destructive) {
                close()
                app.signOut()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Cached cloud chats and the saved freebuff.com session on this device will be removed. Your Freebuff account is not changed.")
        }
    }
}
