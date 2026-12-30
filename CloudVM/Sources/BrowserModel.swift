import SwiftUI
import WebKit

/// Small state object that connects the web view to the SwiftUI view.
@MainActor
final class BrowserModel: ObservableObject {
    @Published var errorMessage: String?

    weak var webView: WKWebView?
    var retryAction: (() -> Void)?

    func retry() {
        retryAction?()
    }
}
