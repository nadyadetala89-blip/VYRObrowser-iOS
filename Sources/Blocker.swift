import WebKit

// Блокировщик на встроенных правилах WebKit: короткий список популярных рекламных и трекинговых доменов
enum Blocker {
    static let domains = [
        "doubleclick.net", "googlesyndication.com", "googleadservices.com", "google-analytics.com",
        "googletagmanager.com", "googletagservices.com", "adnxs.com", "adsrvr.org", "criteo.com", "criteo.net",
        "taboola.com", "outbrain.com", "scorecardresearch.com", "amazon-adsystem.com", "rubiconproject.com",
        "pubmatic.com", "openx.net", "adfox.ru", "an.yandex.ru", "mc.yandex.ru", "ad.mail.ru", "top-fwz1.mail.ru",
        "hotjar.com", "mgid.com", "popads.net", "propellerads.com", "adriver.ru", "begun.ru"
    ]

    @MainActor
    static func compile() async -> WKContentRuleList? {
        let rules: [[String: Any]] = domains.map { domain in
            let escaped = domain.replacingOccurrences(of: ".", with: "\\.")
            return [
                "trigger": ["url-filter": "^https?://([^/]*\\.)?\(escaped)[:/]", "load-type": ["third-party"]],
                "action": ["type": "block"]
            ]
        }
        guard let data = try? JSONSerialization.data(withJSONObject: rules),
              let json = String(data: data, encoding: .utf8) else { return nil }
        return try? await WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "vyro", encodedContentRuleList: json)
    }
}
