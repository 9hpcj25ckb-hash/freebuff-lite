import Foundation
import Security

/// Keeps the freebuff.com web session cookies in the shared HTTP cookie store
/// and a Keychain snapshot, so URLSession sends the same session as the
/// in-app WKWebView sign-in.
enum CookieStore {
    private static let service = "com.nirab.freebuffnative.session"
    private static let account = "web-cookies"

    private static func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    static func isFreebuffCookie(_ cookie: HTTPCookie) -> Bool {
        let domain = cookie.domain.lowercased()
        return domain == "freebuff.com" || domain.hasSuffix(".freebuff.com")
    }

    /// Copies the cookies into the shared store and saves a snapshot.
    static func save(_ cookies: [HTTPCookie]) {
        let webCookies = cookies.filter(isFreebuffCookie)
        for cookie in webCookies {
            HTTPCookieStorage.shared.setCookie(cookie)
        }
        var list: [[String: Any]] = []
        for cookie in webCookies {
            var dict: [String: Any] = [:]
            for (key, value) in cookie.properties ?? [:] {
                if let date = value as? Date {
                    dict[key.rawValue] = date
                } else if let text = value as? String {
                    dict[key.rawValue] = text
                } else {
                    dict[key.rawValue] = String(describing: value)
                }
            }
            if !dict.isEmpty { list.append(dict) }
        }
        guard !list.isEmpty,
              let data = try? PropertyListSerialization.data(fromPropertyList: list, format: .binary, options: 0) else { return }
        SecItemDelete(baseQuery() as CFDictionary)
        var item = baseQuery()
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    /// Restores the saved cookies into the shared store on launch.
    @discardableResult
    static func restore() -> Bool {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let list = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [[String: Any]] else {
            return false
        }
        var restored = 0
        for dict in list {
            var properties: [HTTPCookiePropertyKey: Any] = [:]
            for (key, value) in dict {
                properties[HTTPCookiePropertyKey(key)] = value
            }
            if let cookie = HTTPCookie(properties: properties) {
                HTTPCookieStorage.shared.setCookie(cookie)
                restored += 1
            }
        }
        return restored > 0
    }

    static func clear() {
        for cookie in HTTPCookieStorage.shared.cookies ?? [] where isFreebuffCookie(cookie) {
            HTTPCookieStorage.shared.deleteCookie(cookie)
        }
        SecItemDelete(baseQuery() as CFDictionary)
    }

    /// True when the shared store holds a NextAuth session cookie for freebuff.com.
    static func hasAuthCookie() -> Bool {
        for cookie in HTTPCookieStorage.shared.cookies ?? [] where isFreebuffCookie(cookie) {
            let name = cookie.name.lowercased()
            if name.contains("session-token") || name.contains("authjs") || name.contains("next-auth") {
                return true
            }
        }
        return false
    }
}
