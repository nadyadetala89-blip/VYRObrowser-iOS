import SwiftUI
import WebKit

struct Page: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var url: URL
    var date = Date()
}

enum Theme: String, CaseIterable, Identifiable {
    case violet = "Фиолетовая", magenta = "Маджента", cyan = "Циан", lime = "Лайм", red = "Красная"
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .violet: return Color(red: 0.55, green: 0.24, blue: 1)
        case .magenta: return Color(red: 1, green: 0.17, blue: 0.84)
        case .cyan: return Color(red: 0.1, green: 0.89, blue: 1)
        case .lime: return Color(red: 0.65, green: 1, blue: 0.24)
        case .red: return Color(red: 1, green: 0.23, blue: 0.31)
        }
    }
}

@MainActor
final class BrowserStore: ObservableObject {
    @Published var tabs: [Tab] = []
    @Published var currentID = UUID()
    @Published var bookmarks: [Page] = BrowserStore.load("bookmarks") { didSet { BrowserStore.save(bookmarks, "bookmarks") } }
    @Published var history: [Page] = BrowserStore.load("history") { didSet { BrowserStore.save(history, "history") } }
    @Published var theme = Theme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .violet {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme") }
    }
    @Published var blocking = UserDefaults.standard.object(forKey: "blocking") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(blocking, forKey: "blocking")
            tabs.forEach { applyRules(to: $0.webView); $0.webView.reload() }
        }
    }
    private var rules: WKContentRuleList?

    var accent: Color { theme.color }
    var current: Tab { tabs.first { $0.id == currentID } ?? tabs[0] }

    init() {
        newTab()
        Task {
            rules = await Blocker.compile()
            tabs.forEach { applyRules(to: $0.webView) }
        }
    }

    @discardableResult
    func newTab(_ url: URL? = nil) -> Tab {
        let tab = Tab(store: self)
        applyRules(to: tab.webView)
        tabs.append(tab)
        currentID = tab.id
        if let url { tab.load(url) }
        return tab
    }

    func close(_ tab: Tab) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tab.webView.stopLoading()
        tabs.remove(at: index)
        if tabs.isEmpty { newTab() }
        else if currentID == tab.id { currentID = tabs[min(index, tabs.count - 1)].id }
    }

    private func applyRules(to webView: WKWebView) {
        let controller = webView.configuration.userContentController
        controller.removeAllContentRuleLists()
        if blocking, let rules { controller.add(rules) }
    }

    func remember(_ url: URL, title: String) {
        guard history.first?.url != url else { return }
        history.insert(Page(title: title.isEmpty ? url.absoluteString : title, url: url), at: 0)
        if history.count > 1000 { history.removeLast(history.count - 1000) }
    }

    func isBookmarked(_ url: URL?) -> Bool { bookmarks.contains { $0.url == url } }

    func toggleBookmark(_ tab: Tab) {
        guard let url = tab.url else { return }
        if isBookmarked(url) { bookmarks.removeAll { $0.url == url } }
        else { bookmarks.insert(Page(title: tab.title, url: url), at: 0) }
    }

    func clearData() async {
        history = []
        await WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
    }

    private static func load(_ key: String) -> [Page] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Page].self, from: data)) ?? []
    }

    private static func save(_ pages: [Page], _ key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(pages), forKey: key)
    }
}
