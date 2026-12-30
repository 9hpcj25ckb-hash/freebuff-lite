import SwiftUI
import WebKit

struct WebView: UIViewRepresentable {
    @ObservedObject var model: BrowserModel

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let coordinator = context.coordinator
        let configuration = WebViewFactory.makeConfiguration()
        let webView = WKWebView(frame: .zero, configuration: configuration)

        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.customUserAgent = AppConfig.safariUserAgent
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        webView.isOpaque = true
        webView.backgroundColor = .black
        webView.underPageBackgroundColor = .black
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]

        let scrollView = webView.scrollView
        scrollView.backgroundColor = .black
        scrollView.showsVerticalScrollIndicator = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.alwaysBounceVertical = false
        scrollView.alwaysBounceHorizontal = false
        scrollView.bounces = false
        // The web view already sits inside the safe area. Do not add extra
        // content insets on top of that.
        scrollView.contentInsetAdjustmentBehavior = .never

        coordinator.attach(to: webView)
        webView.load(URLRequest(url: AppConfig.homeURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.detach()
    }
}

@MainActor
enum WebViewFactory {
    static func makeConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()

        // Default data store: cookies and localStorage persist between launches.
        configuration.websiteDataStore = .default()

        // Inline video and autoplay without a tap.
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []

        // JavaScript, target=_blank windows and the fullscreen API. The site
        // uses a webkit-prefixed fullscreen element.
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.preferences.isElementFullscreenEnabled = true

        return configuration
    }
}

@MainActor
final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
    private let model: BrowserModel
    private weak var webView: WKWebView?
    private var memoryObserver: NSObjectProtocol?

    private var lastRequestedURL = AppConfig.homeURL

    init(model: BrowserModel) {
        self.model = model
    }

    // MARK: - Setup and teardown

    func attach(to webView: WKWebView) {
        self.webView = webView
        model.webView = webView
        model.retryAction = { [weak self] in self?.retry() }

        memoryObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleMemoryWarning() }
        }
    }

    func detach() {
        if let observer = memoryObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        memoryObserver = nil
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView?.uiDelegate = nil
    }

    // MARK: - Memory handling

    private func handleMemoryWarning() {
        // Clear only memory caches. Cookies and localStorage (which hold the
        // Cloud VM session and settings) are never touched.
        let types: Set<String> = [
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeFetchCache
        ]
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) {}
        URLCache.shared.removeAllCachedResponses()
    }

    // MARK: - Navigation policy

    // Every page navigation stays inside the app. Non-web schemes go to the
    // system handler.
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        guard isMainFrame, let url = navigationAction.request.url, let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow)
            return
        }

        switch scheme {
        case "http", "https":
            lastRequestedURL = url
            decisionHandler(.allow)
        case "about", "data", "blob":
            decisionHandler(.allow)
        default:
            // mailto:, tel: and other non-web schemes go to the system handler.
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if navigationResponse.isForMainFrame,
           let response = navigationResponse.response as? HTTPURLResponse,
           response.statusCode >= 500 {
            // A dead worker or a Cloudflare error page. Show the retry screen
            // instead of the error page.
            model.errorMessage = "The server returned error \(response.statusCode)."
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    // target=_blank links and popups load in the same web view.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased() {
            switch scheme {
            case "http", "https":
                lastRequestedURL = url
                webView.load(navigationAction.request)
            case "about", "data", "blob":
                webView.load(navigationAction.request)
            default:
                UIApplication.shared.open(url)
            }
        }
        return nil
    }

    // MARK: - Navigation callbacks

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        model.errorMessage = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        model.errorMessage = nil
        if let url = webView.url, isWebURL(url) {
            lastRequestedURL = url
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleFailure(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleFailure(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // The renderer ran out of memory or crashed. Load the page again.
        model.errorMessage = nil
        if let url = webView.url, isWebURL(url) {
            lastRequestedURL = url
        }
        webView.load(URLRequest(url: lastRequestedURL))
    }

    private func handleFailure(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        if nsError.domain == "WebKitErrorDomain" && (nsError.code == 101 || nsError.code == 102) { return }

        if let failedURL = nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL, isWebURL(failedURL) {
            lastRequestedURL = failedURL
        }
        if model.errorMessage == nil {
            model.errorMessage = nsError.localizedDescription
        }
    }

    func retry() {
        model.errorMessage = nil
        webView?.load(URLRequest(url: lastRequestedURL))
    }

    private func isWebURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased() ?? ""
        return scheme == "http" || scheme == "https"
    }

    // MARK: - Media capture permissions

    // Grant camera and microphone access to the page (and to the Hyperbeam
    // stream iframe inside it) without a second prompt.
    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        decisionHandler(.grant)
    }

    // MARK: - JavaScript dialogs

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(alert, fallback: { completionHandler() })
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(alert, fallback: { completionHandler(false) })
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { field in
            field.text = defaultText
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak alert] _ in
            completionHandler(alert?.textFields?.first?.text)
        })
        present(alert, fallback: { completionHandler(nil) })
    }

    private func present(_ alert: UIAlertController, fallback: @escaping () -> Void) {
        if let controller = topViewController() {
            controller.present(alert, animated: true)
        } else {
            fallback()
        }
    }

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        let window = windows.first { $0.isKeyWindow } ?? windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
