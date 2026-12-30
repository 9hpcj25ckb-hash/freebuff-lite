import Foundation

enum AppConfig {
    /// The Cloud VM site this app wraps.
    static let homeURL = URL(string: "https://cloud-vm.nirabkca.workers.dev/")!

    /// Stock iPad Safari user agent, so the site treats the app like Safari.
    static let safariUserAgent =
        "Mozilla/5.0 (iPad; CPU OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
}
