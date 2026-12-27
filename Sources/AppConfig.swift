import Foundation

enum AppConfig {
    static let homeURL = URL(string: "https://freebuff.com/cloud")!

    /// Links on these domains (and their subdomains) stay inside the web view.
    /// Everything else opens in Safari.
    static let inAppDomains = [
        "freebuff.com",
        "github.com",
        "google.com"
    ]

    /// Stock iPad Safari user agent, so the site treats the app like Safari.
    static let safariUserAgent =
        "Mozilla/5.0 (iPad; CPU OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    static let adBlockRuleIdentifier = "FreebuffLiteAdBlock"
    static let blockAdsKey = "blockAds"

    static func staysInApp(host: String) -> Bool {
        let lowercased = host.lowercased()
        return inAppDomains.contains { domain in
            lowercased == domain || lowercased.hasSuffix("." + domain)
        }
    }
}
