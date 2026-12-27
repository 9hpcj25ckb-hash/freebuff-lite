import SwiftUI
import SafariServices

struct RootView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        Group {
            if app.user != nil {
                MainView()
            } else {
                LoginView()
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.2), value: app.user?.id)
        .preferredColorScheme(app.themeMode.colorScheme)
        .fullScreenCover(isPresented: $app.showWebLogin) {
            WebLoginScreen()
                .environmentObject(app)
        }
    }
}

/// Shows the hosted Freebuff login page in Safari's view controller for the
/// optional browser-code sign-in. The app polls the login code at the same
/// time and closes the sheet on success.
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let configuration = SFSafariViewController.Configuration()
        configuration.entersReaderIfAvailable = false
        let controller = SFSafariViewController(url: url, configuration: configuration)
        controller.preferredControlTintColor = UIColor(red: 0.373, green: 0.647, blue: 0.267, alpha: 1.0)
        controller.dismissButtonStyle = .done
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

struct LoginView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 20)

                BrandMark(size: 60)

                Text("Freebuff")
                    .font(.system(size: 33, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.top, 12)

                Text("LITE")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .kerning(2.4)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 3)

                MascotView(scale: 0.88)
                    .padding(.vertical, 10)

                Text("Your free AI, native and fast.")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Sign in with your freebuff.com account. Your real cloud chats, Buffy thread, models and usage load from freebuff.com.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 340)
                    .padding(.top, 8)
                    .padding(.horizontal, 24)

                Spacer(minLength: 18)

                VStack(spacing: 12) {
                    if let notice = app.statusNotice {
                        noticeBox(notice, color: Theme.textSecondary, background: Theme.surfaceAlt)
                    }
                    if let error = app.loginError {
                        noticeBox(error, color: Theme.danger, background: Theme.dangerBg)
                    }

                    if app.isLoginPending {
                        HStack(spacing: 10) {
                            ProgressView().controlSize(.small)
                            Text("Waiting for sign-in in the browser…")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Button("Open the sign-in page again") {
                            app.reopenLoginPage()
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.accent)

                        Button("Cancel") {
                            app.cancelPendingLogin()
                        }
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                    } else {
                        Button {
                            app.beginWebLogin()
                        } label: {
                            Text("Sign in at freebuff.com")
                                .font(.system(size: 17, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color.white)
                                .frame(maxWidth: 340)
                                .frame(height: 52)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(Theme.accent)
                                )
                        }
                        .buttonStyle(.plain)

                        Button {
                            app.beginLogin()
                        } label: {
                            Text("Use browser code sign-in instead")
                                .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(Theme.accent)
                                .frame(maxWidth: 340)
                                .frame(height: 42)
                        }
                        .buttonStyle(.plain)
                    }

                    Text("If Google blocks the in-app browser, use GitHub or Apple there, or browser code sign-in. Unofficial client. Not affiliated with Freebuff.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.textSecondary.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 340)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 18)
            }
        }
        .sheet(item: $app.loginSheet, onDismiss: { app.loginSheetDismissed() }) { item in
            SafariView(url: item.url)
                .ignoresSafeArea()
        }
    }

    private func noticeBox(_ text: String, color: Color, background: Color) -> some View {
        Text(text)
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: 360)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(background))
    }
}
