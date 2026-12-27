import SwiftUI
import WebKit

/// Full-screen in-app browser that signs in at freebuff.com and captures the
/// session cookies for the app's URLSession.
struct WebLoginScreen: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    app.cancelWebLogin()
                } label: {
                    Text("Cancel")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                Text("Sign in at freebuff.com")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("Cancel")
                    .font(.system(size: 16, weight: .medium))
                    .opacity(0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Theme.surface)

            Divider().overlay(Theme.border)

            WebLoginWebView { user, cookies in
                app.finishWebLogin(user: user, cookies: cookies)
            }
            .background(Theme.bg)
        }
        .background(Theme.bg.ignoresSafeArea())
    }
}

struct WebLoginWebView: UIViewRepresentable {
    let onSignedIn: (WorkspaceUser, [HTTPCookie]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSignedIn: onSignedIn)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        // Safari-like user agent so Google sign-in does not reject the embedded browser.
        configuration.applicationNameForUserAgent = "Version/18.0 Mobile/15E148 Safari/604.1"
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = UIColor(Theme.bg)
        context.coordinator.webView = webView
        if let url = URL(string: "https://freebuff.com/login") {
            webView.load(URLRequest(url: url))
        }
        context.coordinator.startPolling()
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.stop()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let onSignedIn: (WorkspaceUser, [HTTPCookie]) -> Void
        weak var webView: WKWebView?
        private var pollTask: Task<Void, Never>?
        private var finished = false
        private var checking = false

        init(onSignedIn: @escaping (WorkspaceUser, [HTTPCookie]) -> Void) {
            self.onSignedIn = onSignedIn
        }

        func startPolling() {
            pollTask?.cancel()
            pollTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    guard let self, !self.finished, !Task.isCancelled else { return }
                    await self.checkCookies()
                }
            }
        }

        func stop() {
            pollTask?.cancel()
            pollTask = nil
        }

        func checkCookies() async {
            guard !finished, !checking, let webView else { return }
            checking = true
            defer { checking = false }
            let cookies: [HTTPCookie] = await withCheckedContinuation { continuation in
                webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { list in
                    continuation.resume(returning: list.filter { CookieStore.isFreebuffCookie($0) })
                }
            }
            let hasSession = cookies.contains { cookie in
                let name = cookie.name.lowercased()
                return name.contains("session-token") || name.contains("authjs")
            }
            guard hasSession else { return }
            for cookie in cookies {
                HTTPCookieStorage.shared.setCookie(cookie)
            }
            guard let auth = try? await WebAPI().workspaceAuth(),
                  let user = auth.user,
                  !user.id.isEmpty else {
                return
            }
            guard !finished else { return }
            finished = true
            stop()
            onSignedIn(user, cookies)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Task { [weak self] in
                await self?.checkCookies()
            }
        }

        /// Keeps target=_blank / window.open OAuth links in the same web view.
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }
}
