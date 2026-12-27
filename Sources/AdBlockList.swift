import Foundation

/// WebKit content rule list that blocks common ad and tracker domains.
enum AdBlockList {
    static let domains = [
        "doubleclick.net",
        "googlesyndication.com",
        "google-analytics.com",
        "googletagmanager.com",
        "hotjar.com",
        "mixpanel.com",
        "segment.io",
        "facebook.net"
    ]

    /// JSON text in the WebKit content blocker format.
    static var json: String {
        let rules: [[String: Any]] = domains.map { domain in
            let escapedDomain = domain.replacingOccurrences(of: ".", with: "\\.")
            let urlFilter = "^https?://([a-z0-9-]+\\.)*\(escapedDomain)(:[0-9]+)?([/?#]|$)"
            return [
                "trigger": ["url-filter": urlFilter],
                "action": ["type": "block"]
            ]
        }
        guard
            let data = try? JSONSerialization.data(withJSONObject: rules),
            let text = String(data: data, encoding: .utf8)
        else {
            return "[]"
        }
        return text
    }
}
