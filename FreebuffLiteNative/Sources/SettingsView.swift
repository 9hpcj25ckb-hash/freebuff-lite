import SwiftUI
import UIKit

/// Settings: General, Appearance, Notifications, Storage, Buffy and Usage.
/// Only controls that really work are shown.
struct SettingsView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Theme.accentSoft)
                            .frame(width: 46, height: 46)
                            .overlay(
                                Text(app.user?.initial ?? "F")
                                    .font(.system(size: 19, weight: .bold, design: .rounded))
                                    .foregroundStyle(Theme.accent)
                            )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.user?.displayName ?? "Freebuff user")
                                .font(.system(size: 17, weight: .semibold))
                            if let email = app.user?.email, !email.isEmpty {
                                Text(email)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }

                Section("Settings") {
                    NavigationLink {
                        GeneralSettingsView()
                    } label: {
                        SettingsRow(icon: "gearshape", title: "General", subtitle: "Account, default model, app info")
                    }
                    NavigationLink {
                        AppearanceSettingsView()
                    } label: {
                        SettingsRow(icon: "paintbrush", title: "Appearance", subtitle: "Theme")
                    }
                    NavigationLink {
                        NotificationsSettingsView()
                    } label: {
                        SettingsRow(icon: "bell", title: "Notifications", subtitle: "Reply alerts on this device")
                    }
                    NavigationLink {
                        StorageSettingsView()
                    } label: {
                        SettingsRow(icon: "internaldrive", title: "Storage", subtitle: "Cached chats and models")
                    }
                    NavigationLink {
                        BuffySettingsView()
                    } label: {
                        SettingsRow(icon: "face.smiling", title: "Buffy", subtitle: "Your real freebuff.com Buffy thread")
                    }
                    NavigationLink {
                        UsageSettingsView()
                    } label: {
                        SettingsRow(icon: "chart.bar", title: "Usage", subtitle: "Hours, plan and activity")
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct SettingsRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accentSoft))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 16, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - General

private struct GeneralSettingsView: View {
    @EnvironmentObject private var app: AppModel
    @State private var confirmSignOut = false

    private var versionText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        List {
            Section("Account") {
                LabeledContent("Name", value: app.user?.displayName ?? "—")
                if let email = app.user?.email, !email.isEmpty {
                    LabeledContent("Email", value: email)
                }
                if let id = app.user?.id, !id.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Account ID")
                            .font(.system(size: 15))
                        Text(id)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
                Button {
                    app.refreshAccount()
                } label: {
                    HStack(spacing: 8) {
                        Text("Refresh account")
                        if app.modelsLoading {
                            ProgressView().controlSize(.mini)
                        }
                    }
                }
            }

            Section {
                Picker("Default model", selection: Binding(
                    get: { app.defaultModel().key },
                    set: { app.selectDefaultModel($0) }
                )) {
                    ForEach(app.models) { model in
                        Text(model.name).tag(model.key)
                    }
                }
                .pickerStyle(.navigationLink)
                Button {
                    app.loadModels(force: true)
                } label: {
                    HStack {
                        Text("Refresh model list")
                        Spacer()
                        if app.modelsLoading {
                            ProgressView().controlSize(.mini)
                        } else {
                            Text("\(app.models.count) models")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if let error = app.modelsError {
                    Text("Model list: \(error)")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("Models")
            } footer: {
                Text("New chats use the default model. You can change the model for any chat from the chip at the top of the chat. Only open models from freebuff.com are listed.")
            }

            Section("About") {
                LabeledContent("Version", value: versionText)
                LabeledContent("Server", value: "freebuff.com")
                LabeledContent("Sign-in", value: (app.user?.authToken.isEmpty ?? true) ? "freebuff.com session" : "Browser code")
            }

            Section {
                Button(role: .destructive) {
                    confirmSignOut = true
                } label: {
                    Text("Sign out")
                }
            }
        }
        .navigationTitle("General")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Sign out of Freebuff Lite?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Sign out", role: .destructive) {
                app.showSettings = false
                app.signOut()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Cached cloud chats and the saved freebuff.com session on this device will be removed. Your Freebuff account is not changed.")
        }
    }
}

// MARK: - Appearance

private struct AppearanceSettingsView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        List {
            Section {
                ForEach(ThemeMode.allCases) { mode in
                    Button {
                        app.themeMode = mode
                    } label: {
                        HStack {
                            Text(mode.title)
                                .foregroundStyle(.primary)
                            Spacer()
                            if app.themeMode == mode {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Theme")
            } footer: {
                Text("System follows the iPad's light or dark setting. The theme applies to the whole app on this device.")
            }

            Section("Preview") {
                HStack(spacing: 12) {
                    BrandMark(size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Freebuff Lite")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                        Text("Native chat, real cloud chats and Buffy.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.bg))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.border, lineWidth: 1))
            }
        }
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Notifications

private struct NotificationsSettingsView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        List {
            Section {
                Toggle("Reply alerts", isOn: Binding(
                    get: { app.replyAlertsEnabled },
                    set: { app.setReplyAlerts($0) }
                ))
                if app.notificationsDenied {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Notifications are turned off for Freebuff Lite in iOS Settings.")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        Button("Open iOS Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                }
            } header: {
                Text("On this device")
            } footer: {
                Text("Shows a notification when a reply finishes while Freebuff Lite is in the background. Desktop-only notification controls from freebuff.com are not available in this app.")
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            app.refreshNotificationStatus()
        }
    }
}

// MARK: - Storage

private struct StorageSettingsView: View {
    @EnvironmentObject private var app: AppModel
    @State private var confirmClearChats = false
    @State private var confirmClearModels = false

    private var sizeText: String {
        ByteCountFormatter.string(fromByteCount: app.storageBytes, countStyle: .file)
    }

    var body: some View {
        List {
            Section("Local cache") {
                LabeledContent("Cached cloud chats", value: "\(app.storageChatCount)")
                LabeledContent("Cache size", value: sizeText)
                Button("Refresh") {
                    app.refreshStorageStats()
                }
            }

            Section {
                Button(role: .destructive) {
                    confirmClearChats = true
                } label: {
                    Text("Clear cached chats")
                }
                Button(role: .destructive) {
                    confirmClearModels = true
                } label: {
                    Text("Clear model cache")
                }
            } header: {
                Text("Clear")
            } footer: {
                Text("Clearing cached chats removes saved transcripts on this device; your chats stay on freebuff.com and load again when opened. The model cache is replaced by the next model list refresh.")
            }
        }
        .navigationTitle("Storage")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            app.refreshStorageStats()
        }
        .confirmationDialog("Clear cached chats on this device?", isPresented: $confirmClearChats, titleVisibility: .visible) {
            Button("Clear cached chats", role: .destructive) {
                app.clearCachedChats()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Chats stay on freebuff.com. The open chat keeps its messages; other chats reload when opened.")
        }
        .confirmationDialog("Clear the cached model list?", isPresented: $confirmClearModels, titleVisibility: .visible) {
            Button("Clear model cache", role: .destructive) {
                app.clearModelCache()
                app.loadModels(force: true)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The model list is fetched again from freebuff.com.")
        }
    }
}

// MARK: - Buffy

private struct BuffySettingsView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        List {
            Section("Buffy thread") {
                if let id = app.buffyChatID {
                    LabeledContent("Status", value: "Connected")
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Thread ID")
                            .font(.system(size: 15))
                        Text(id)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                    if let info = app.buffyInfo {
                        LabeledContent("Started", value: info.started == true ? "Yes" : "Not yet")
                        LabeledContent("Onboarding", value: info.onboarding?.stage?.nilIfEmpty ?? "Done")
                    }
                } else if app.buffyLoading {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Loading Buffy…")
                            .foregroundStyle(.secondary)
                    }
                } else if let error = app.buffyError {
                    Text("Could not load Buffy — \(error)")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.danger)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Buffy is not loaded yet.")
                        .foregroundStyle(.secondary)
                }
                Button {
                    app.loadBuffy(force: true)
                } label: {
                    HStack(spacing: 8) {
                        Text("Refresh Buffy")
                        if app.buffyLoading {
                            ProgressView().controlSize(.mini)
                        }
                    }
                }
                Button {
                    app.showSettings = false
                    app.openBuffy()
                } label: {
                    Text("Open Buffy chat")
                }
            }

            Section {
                EmptyView()
            } footer: {
                Text("Buffy is the same thread as on freebuff.com. Messages sent here appear on the web, and replies from the web appear here. Use the model chip at the top of the Buffy chat to pick the model.")
            }
        }
        .navigationTitle("Buffy")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if app.buffyInfo == nil {
                app.loadBuffy(force: false)
            }
        }
    }
}

// MARK: - Usage

private struct UsageSettingsView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        List {
            if app.usageLoading && app.usageStatus == nil && app.usageSummary == nil {
                Section {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Loading usage…")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if let error = app.usageError {
                Section {
                    Text(error)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let status = app.usageStatus {
                hoursSection(status)
                sessionSection(status)
            }
            if let summary = app.usageSummary {
                activitySection(summary)
            }
            if !app.usageLoading, app.usageStatus == nil, app.usageSummary == nil, app.usageError == nil {
                Section {
                    Text("No usage data yet.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Usage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    app.loadUsage(force: true)
                } label: {
                    if app.usageLoading {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(app.usageLoading)
                .accessibilityLabel("Refresh usage")
            }
        }
        .task {
            app.loadUsage(force: false)
        }
    }

    @ViewBuilder
    private func hoursSection(_ status: FreebuffSession) -> some View {
        if let freebucks = status.freebucks {
            Section {
                if let daily = freebucks.daily {
                    let limit = daily.limit
                    let remaining = daily.remaining
                    let spent: Double? = {
                        if let limit, let remaining { return limit - min(limit, remaining) }
                        return daily.spent
                    }()
                    let total = max(limit ?? 0, 0.0001)
                    let used = min(max(spent ?? 0, 0), total)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Daily hours")
                            Spacer()
                            Text("\(UsageFormat.hours(remaining)) left")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                        }
                        ProgressView(value: used, total: total)
                            .tint(Theme.accent)
                        Text("\(UsageFormat.duration(spent)) used of \(UsageFormat.duration(limit))")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                    if let note = daily.note?.trimmed.nilIfEmpty {
                        Text(note)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let reset = CloudDates.parse(daily.resetAt) {
                        LabeledContent("Resets", value: TimeText.relative(reset))
                    }
                }
                if let balance = freebucks.balance {
                    LabeledContent("Balance", value: UsageFormat.hours(balance))
                }
                if freebucks.quotaExempt == true {
                    LabeledContent("Quota", value: "Exempt")
                }
            } header: {
                Text("Free time")
            } footer: {
                Text("1 hour = 5 Freebucks on DeepSeek V4.1 Flash. Models with a multiplier use more hours per session hour.")
            }
        }
    }

    @ViewBuilder
    private func sessionSection(_ status: FreebuffSession) -> some View {
        Section("Session & plan") {
            LabeledContent("Plan", value: planName(status))
            LabeledContent("Session", value: sessionLabel(status.status))
            if let model = status.model?.trimmed.nilIfEmpty {
                LabeledContent("Model", value: ModelOption.displayName(for: model) ?? model)
            }
            if let expires = CloudDates.parse(status.expiresAt), status.status == "active" {
                LabeledContent("Session ends", value: TimeText.relative(expires))
            }
            if let usage = status.subscription?.usage {
                if let dayUsed = usage.dayUsed, let dayLimit = usage.dayLimit {
                    LabeledContent("Today", value: "\(UsageFormat.whole(dayUsed)) / \(UsageFormat.whole(dayLimit))")
                }
                if let used = usage.fiveDayUsed, let limit = usage.fiveDayLimit {
                    LabeledContent("Last 5 days", value: "\(UsageFormat.whole(used)) / \(UsageFormat.whole(limit))")
                }
                if let used = usage.monthUsed, let limit = usage.monthLimit {
                    LabeledContent("This month", value: "\(UsageFormat.whole(used)) / \(UsageFormat.whole(limit))")
                }
                if let ends = CloudDates.parse(usage.periodEndsAt) {
                    LabeledContent("Period ends", value: TimeText.relative(ends))
                }
            }
        }
    }

    private func planName(_ status: FreebuffSession) -> String {
        if let tiers = status.subscription?.tiers {
            if let current = tiers.first(where: { $0.current == true })?.displayName?.nilIfEmpty {
                return current
            }
            if let tierId = status.subscription?.tierId, let match = tiers.first(where: { $0.id == tierId })?.displayName?.nilIfEmpty {
                return match
            }
        }
        if let tierId = status.subscription?.tierId?.nilIfEmpty {
            return tierId.capitalized
        }
        switch (status.accessTier ?? "").lowercased() {
        case "free": return "Free"
        case "limited": return "Free (limited)"
        case "subscriber": return "Subscriber"
        case "": return status.freebucks?.planId?.nilIfEmpty?.capitalized ?? "Free"
        default: return (status.accessTier ?? "").capitalized
        }
    }

    private func sessionLabel(_ raw: String) -> String {
        switch raw.lowercased() {
        case "active": return "Active"
        case "none": return "None"
        case "ended": return "Ended"
        case "superseded": return "Replaced by another app"
        default: return raw.capitalized
        }
    }

    @ViewBuilder
    private func activitySection(_ summary: UsageSummary) -> some View {
        Section("Activity") {
            if let streak = summary.streak {
                LabeledContent("Current streak", value: "\(UsageFormat.whole(streak.current)) days")
                LabeledContent("Longest streak", value: "\(UsageFormat.whole(streak.longest)) days")
                LabeledContent("Active today", value: streak.todayUsed == true ? "Yes" : "Not yet")
            }
            let windowDays = Int(summary.windowDays ?? 0)
            if windowDays > 0 {
                LabeledContent("Active days", value: "\(summary.activeDates.count) of \(windowDays)")
            }
            if let allTime = summary.allTimeActiveDays {
                LabeledContent("Active days (all time)", value: UsageFormat.whole(allTime))
            }
        }
        Section("Messages & tokens") {
            if let recent = summary.recent {
                if let days = recent.days {
                    LabeledContent("Recent window", value: "\(UsageFormat.whole(days)) days")
                }
                if let messages = recent.messages {
                    LabeledContent("Messages", value: UsageFormat.whole(messages))
                }
                if let tokens = recent.totalTokens {
                    LabeledContent("Tokens", value: UsageFormat.compact(tokens))
                }
            }
            if let lifetime = summary.lifetime {
                if let days = lifetime.days {
                    LabeledContent("Lifetime days", value: UsageFormat.whole(days))
                }
                if let tokens = lifetime.totalTokens {
                    LabeledContent("Lifetime tokens", value: UsageFormat.compact(tokens))
                }
            }
        }
    }
}

// MARK: - Formatting helpers

enum UsageFormat {
    /// Hours left/used: 1 hour = 5 Freebucks, rounded down like the web app.
    static func hours(_ freebucks: Double?) -> String {
        guard let value = freebucks, value.isFinite else { return "—" }
        let hours = Int(floor(max(0, value) / 5 + 1e-9))
        return "\(hours) \(hours == 1 ? "hr" : "hrs")"
    }

    /// Clock style duration (H:MM) for a Freebucks amount.
    static func duration(_ freebucks: Double?) -> String {
        guard let value = freebucks, value.isFinite else { return "—" }
        let minutes = Int(floor(60 * max(0, value) / 5 + 1e-9))
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    static func whole(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: Int(value))) ?? "\(Int(value))"
    }

    static func compact(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        let n = Int(value)
        if n >= 1_000_000_000 { return String(format: "%.1fB", Double(n) / 1_000_000_000) }
        if n >= 1_000_000 { return String(format: "%.1fM", Double(n) / 1_000_000) }
        if n >= 10_000 { return String(format: "%.1fK", Double(n) / 1_000) }
        return whole(Double(n))
    }
}
