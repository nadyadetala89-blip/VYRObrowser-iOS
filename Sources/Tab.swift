import SwiftUI
import WebKit

@MainActor
final class Tab: NSObject, ObservableObject, Identifiable, WKNavigationDelegate, WKUIDelegate {
    let id = UUID()
    let webView: WKWebView
    @Published var url: URL?
    @Published var title = "Новая вкладка"
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var progress = 1.0
    private weak var store: BrowserStore?
    private var observations: [NSKeyValueObservation] = []

    init(store: BrowserStore) {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        webView = WKWebView(frame: .zero, configuration: configuration)
        self.store = store
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        observations = [
            webView.observe(\.url) { [weak self] _, _ in self?.sync() },
            webView.observe(\.title) { [weak self] _, _ in self?.sync() },
            webView.observe(\.canGoBack) { [weak self] _, _ in self?.sync() },
            webView.observe(\.canGoForward) { [weak self] _, _ in self?.sync() },
            webView.observe(\.estimatedProgress) { [weak self] _, _ in self?.sync() }
        ]
    }

    nonisolated private func sync() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let address = webView.url { url = address }
            if let name = webView.title, !name.isEmpty { title = name }
            canGoBack = webView.canGoBack
            canGoForward = webView.canGoForward
            progress = webView.estimatedProgress
        }
    }

    func load(_ address: URL) {
        url = address
        title = address.host ?? address.absoluteString
        webView.load(URLRequest(url: address))
    }

    func open(_ text: String) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        if value.lowercased().hasPrefix("http://") || value.lowercased().hasPrefix("https://"), let address = URL(string: value) {
            load(address)
        } else if !value.contains(" "), value.contains("."), let address = URL(string: "https://" + value) {
            load(address)
        } else {
            var search = URLComponents(string: "https://www.google.com/search")!
            search.queryItems = [URLQueryItem(name: "q", value: value)]
            load(search.url!)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let address = webView.url, address.scheme?.hasPrefix("http") == true else { return }
        store?.remember(address, title: webView.title ?? "")
    }

    // Сайты не должны сами запускать другие приложения
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let scheme = action.request.url?.scheme?.lowercased() ?? ""
        decisionHandler(["http", "https", "about", "blob", "data"].contains(scheme) ? .allow : .cancel)
    }

    // Ссылки «в новом окне» открываются новой вкладкой
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.targetFrame == nil, let address = action.request.url, address.scheme?.hasPrefix("http") == true {
            store?.newTab(address)
        }
        return nil
    }
}
