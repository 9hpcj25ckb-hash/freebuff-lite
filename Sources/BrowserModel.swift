import SwiftUI
import WebKit

/// Small state object that connects the web view to the SwiftUI views.
@MainActor
final class BrowserModel: ObservableObject {
    @Published var isLoading = false
    @Published var progress: Double = 0
    @Published var errorMessage: String?

    weak var webView: WKWebView?
    var retryAction: (() -> Void)?

    func retry() {
        retryAction?()
    }

    func reload() {
        if webView?.url == nil {
            retryAction?()
        } else {
            webView?.reload()
        }
    }
}
