import SwiftUI
import WebKit

struct WebView: UIViewRepresentable {
    @ObservedObject var model: BrowserModel
    var blockAds: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let coordinator = context.coordinator
        let configuration = WebViewFactory.makeConfiguration()
        let webView = WKWebView(frame: .zero, configuration: configuration)

        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.customUserAgent = AppConfig.safariUserAgent
        webView.isOpaque = true
        webView.backgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground
        webView.underPageBackgroundColor = .systemBackground

        coordinator.attach(to: webView, configuration: configuration)
        coordinator.setAdBlock(enabled: blockAds)
        webView.load(URLRequest(url: AppConfig.homeURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.setAdBlock(enabled: blockAds)
    }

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
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.allowsInlineMediaPlayback = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let controller = configuration.userContentController
        controller.addUserScript(WKUserScript(
            source: SpeedScripts.css,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        ))
        controller.addUserScript(WKUserScript(
            source: SpeedScripts.lazyImages,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: false
        ))

        return configuration
    }
}

@MainActor
final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
    private let model: BrowserModel
    private weak var webView: WKWebView?
    private weak var contentController: WKUserContentController?
    private var progressObservation: NSKeyValueObservation?
    private var notificationObservers: [NSObjectProtocol] = []

    private var lastRequestedURL = AppConfig.homeURL

    // Ad block state. nil means "not set yet".
    private var adBlockEnabled: Bool?
    private var adBlockInFlight = false

    init(model: BrowserModel) {
        self.model = model
    }

    // MARK: - Setup and teardown

    func attach(to webView: WKWebView, configuration: WKWebViewConfiguration) {
        self.webView = webView
        self.contentController = configuration.userContentController
        model.webView = webView
        model.retryAction = { [weak self] in self?.retry() }

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] _, change in
            guard let value = change.newValue else { return }
            Task { @MainActor in
                self?.model.progress = value
            }
        }

        let center = NotificationCenter.default
        notificationObservers.append(center.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleMemoryWarning() }
        })
        notificationObservers.append(center.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleEnterBackground() }
        })
        notificationObservers.append(center.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleEnterForeground() }
        })
    }

    func detach() {
        progressObservation?.invalidate()
        progressObservation = nil
        notificationObservers.forEach { NotificationCenter.default.removeObserver($0) }
        notificationObservers.removeAll()
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView?.uiDelegate = nil
    }

    // MARK: - Ad block

    func setAdBlock(enabled: Bool) {
        guard let contentController = contentController else { return }
        if adBlockEnabled == enabled { return }
        adBlockEnabled = enabled

        if enabled {
            adBlockInFlight = true
            loadOrCompileRuleList()
        } else {
            adBlockInFlight = false
            contentController.removeAllContentRuleLists()
        }
    }

    private func loadOrCompileRuleList() {
        let identifier = AppConfig.adBlockRuleIdentifier
        let json = AdBlockList.json
        guard let store = WKContentRuleListStore.default() else {
            adBlockInFlight = false
            return
        }

        store.lookUpContentRuleList(forIdentifier: identifier) { [weak self] list, _ in
            if let list = list {
                Task { @MainActor in self?.applyCompiledRuleList(list) }
                return
            }
            store.compileContentRuleList(
                forIdentifier: identifier,
                encodedContentRuleList: json
            ) { [weak self] list, error in
                if let error = error {
                    NSLog("Freebuff Lite: content rule list failed: %@", error.localizedDescription)
                }
                Task { @MainActor in self?.applyCompiledRuleList(list) }
            }
        }
    }

    private func applyCompiledRuleList(_ list: WKContentRuleList?) {
        adBlockInFlight = false
        guard adBlockEnabled == true, let list = list, let contentController = contentController else {
            return
        }
        contentController.removeAllContentRuleLists()
        contentController.add(list)
    }

    // MARK: - Memory and background handling

    private func handleMemoryWarning() {
        // Clear only memory caches. Cookies and localStorage (which hold the
        // login) are never touched.
        let types: Set<String> = [
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeFetchCache
        ]
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) {}
        URLCache.shared.removeAllCachedResponses()
    }

    private func handleEnterBackground() {
        webView?.pauseAllMediaPlayback()
        webView?.setAllMediaPlaybackSuspended(true)
    }

    private func handleEnterForeground() {
        webView?.setAllMediaPlaybackSuspended(false)
    }

    // MARK: - Navigation policy

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        // Subframes (iframes, embedded players) always load inside the page.
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        guard isMainFrame, let url = navigationAction.request.url, let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow)
            return
        }

        switch scheme {
        case "http", "https":
            if let host = url.host, AppConfig.staysInApp(host: host) {
                lastRequestedURL = url
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            }
        case "about", "data", "blob":
            decisionHandler(.allow)
        default:
            // mailto:, tel: and other non-web schemes go to the system handler.
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        }
    }

    // Target=_blank links and OAuth popups load in the same web view.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url {
            openInSameWebView(url, request: navigationAction.request)
        }
        return nil
    }

    private func openInSameWebView(_ url: URL, request: URLRequest) {
        guard let scheme = url.scheme?.lowercased() else { return }
        switch scheme {
        case "http", "https":
            if let host = url.host, AppConfig.staysInApp(host: host) {
                lastRequestedURL = url
                webView?.load(request)
            } else {
                UIApplication.shared.open(url)
            }
        case "about", "data", "blob":
            webView?.load(request)
        default:
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Navigation callbacks

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        model.isLoading = true
        model.errorMessage = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        model.isLoading = false
        model.progress = 1
        model.errorMessage = nil
        if let url = webView.url, url.scheme?.lowercased().hasPrefix("http") == true {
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
        if webView.url != nil && webView.url?.absoluteString != "about:blank" {
            webView.reload()
        } else {
            webView.load(URLRequest(url: lastRequestedURL))
        }
    }

    private func handleFailure(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        if nsError.domain == "WebKitErrorDomain" && (nsError.code == 101 || nsError.code == 102) { return }

        model.isLoading = false
        if let failedURL = nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL {
            lastRequestedURL = failedURL
        }
        if model.errorMessage == nil {
            model.errorMessage = nsError.localizedDescription
        }
    }

    func retry() {
        model.errorMessage = nil
        model.isLoading = true
        webView?.load(URLRequest(url: lastRequestedURL))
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
