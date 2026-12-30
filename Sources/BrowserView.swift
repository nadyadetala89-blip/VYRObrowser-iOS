import SwiftUI
import WebKit

enum Panel: String, Identifiable {
    case tabs, library, settings, ai, reader
    var id: String { rawValue }
}

struct BrowserView: View {
    @EnvironmentObject var store: BrowserStore

    var body: some View {
        // .id пересоздаёт экран вкладки при переключении
        TabScreen(tab: store.current).id(store.currentID)
    }
}

struct WebHost: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct TabScreen: View {
    @EnvironmentObject var store: BrowserStore
    @ObservedObject var tab: Tab
    @State private var address = ""
    @State private var panel: Panel?
    @FocusState private var editing: Bool

    var body: some View {
        VStack(spacing: 0) {
            if tab.url == nil { HomeView(tab: tab) }
            else { WebHost(webView: tab.webView) }
            bar
        }
        .background(Color(red: 0.05, green: 0.03, blue: 0.08).ignoresSafeArea())
        .onAppear { address = tab.url?.absoluteString ?? "" }
        .onChange(of: tab.url) { _, url in if !editing { address = url?.absoluteString ?? "" } }
        .sheet(item: $panel) { panel in
            switch panel {
            case .tabs: TabsView()
            case .library: LibraryView(tab: tab)
            case .settings: SettingsView()
            case .ai: AIView(tab: tab)
            case .reader: ReaderView(tab: tab)
            }
        }
    }

    private var bar: some View {
        VStack(spacing: 10) {
            if tab.url != nil && tab.progress < 1 { ProgressView(value: tab.progress) }
            HStack {
                TextField("Поиск или адрес", text: $address)
                    .focused($editing)
                    .keyboardType(.webSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { tab.open(address) }
                    .padding(10)
                    .background(.white.opacity(0.08), in: Capsule())
                    .overlay(Capsule().stroke(store.accent, lineWidth: 1))
                button("arrow.clockwise", "Обновить") { tab.webView.reload() }.disabled(tab.url == nil)
                button(store.isBookmarked(tab.url) ? "star.fill" : "star", "В закладки") { store.toggleBookmark(tab) }.disabled(tab.url == nil)
            }
            HStack {
                button("chevron.left", "Назад") { tab.webView.goBack() }.disabled(!tab.canGoBack)
                Spacer()
                button("chevron.right", "Вперёд") { tab.webView.goForward() }.disabled(!tab.canGoForward)
                Spacer()
                button("doc.plaintext", "Режим чтения") { panel = .reader }.disabled(tab.url == nil)
                Spacer()
                button("sparkles", "VYRO AI") { panel = .ai }
                Spacer()
                button("book", "Закладки и история") { panel = .library }
                Spacer()
                button("square.on.square", "Вкладки, открыто \(store.tabs.count)") { panel = .tabs }
                Spacer()
                button("gearshape", "Настройки") { panel = .settings }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }

    private func button(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon).font(.title3).frame(minWidth: 30, minHeight: 30) }
            .accessibilityLabel(label)
    }
}

struct HomeView: View {
    @EnvironmentObject var store: BrowserStore
    let tab: Tab
    private let sites = [("YouTube", "YT", "https://m.youtube.com"), ("Telegram", "TG", "https://web.telegram.org"),
                         ("ВКонтакте", "VK", "https://m.vk.com"), ("Twitch", "TW", "https://m.twitch.tv")]

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            HStack(spacing: 0) {
                Text("VYRO").fontWeight(.black)
                Text("browser").fontWeight(.light).foregroundStyle(store.accent)
            }
            .font(.system(size: 40))
            .shadow(color: store.accent, radius: 14)
            HStack(spacing: 12) {
                ForEach(sites, id: \.0) { name, mark, link in
                    Button { tab.load(URL(string: link)!) } label: {
                        VStack(spacing: 6) {
                            Text(mark).font(.title2.bold()).foregroundStyle(store.accent)
                            Text(name).font(.caption2).foregroundStyle(.white)
                        }
                        .frame(width: 76, height: 70)
                        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(RadialGradient(colors: [store.accent.opacity(0.35), .clear], center: .center, startRadius: 10, endRadius: 420))
    }
}
