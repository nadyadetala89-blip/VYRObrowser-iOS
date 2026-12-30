import SwiftUI
import WebKit

struct TabsView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.tabs) { tab in
                    Button { store.currentID = tab.id; dismiss() } label: {
                        HStack {
                            Text(tab.title).lineLimit(1)
                            Spacer()
                            if tab.id == store.currentID { Image(systemName: "checkmark") }
                        }
                    }
                }
                .onDelete { offsets in offsets.map { store.tabs[$0] }.forEach(store.close) }
            }
            .navigationTitle("Вкладки")
            .toolbar {
                Button { store.newTab(); dismiss() } label: { Image(systemName: "plus") }.accessibilityLabel("Новая вкладка")
            }
        }
    }
}

struct LibraryView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    let tab: Tab
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Закладки") { rows(store.bookmarks) }
                Section("История") { rows(store.history) }
            }
            .searchable(text: $search)
            .navigationTitle("VYRO Timeline")
        }
    }

    private func rows(_ pages: [Page]) -> some View {
        ForEach(pages.filter { search.isEmpty || "\($0.title) \($0.url)".localizedCaseInsensitiveContains(search) }.prefix(200)) { page in
            Button { tab.load(page.url); dismiss() } label: {
                VStack(alignment: .leading) {
                    Text(page.title).lineLimit(1)
                    Text("\(page.date.formatted(date: .abbreviated, time: .shortened)) · \(page.url.host ?? "")")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var cleared = false

    var body: some View {
        NavigationStack {
            Form {
                Picker("Неоновая тема", selection: $store.theme) {
                    ForEach(Theme.allCases) { Text($0.rawValue).tag($0) }
                }
                Toggle("Блокировщик рекламы", isOn: $store.blocking)
                Button(cleared ? "Готово" : "Очистить историю, кэш и куки", role: .destructive) {
                    Task { await store.clearData(); cleared = true }
                }
            }
            .navigationTitle("Настройки")
        }
    }
}

struct AIView: View {
    let tab: Tab
    @State private var key = KeyStore.read() ?? ""
    @State private var draft = ""
    @State private var question = ""
    @State private var answer = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                if key.isEmpty {
                    Section("Свой API-ключ Gemini или Anthropic. Текст страницы и вопросы уходят владельцу ключа, запросы могут быть платными.") {
                        SecureField("API-ключ", text: $draft)
                        Button("Сохранить") {
                            KeyStore.write(draft.trimmingCharacters(in: .whitespacesAndNewlines))
                            key = KeyStore.read() ?? ""
                            draft = ""
                        }
                    }
                } else {
                    Section {
                        Button("Пересказать страницу") { send("Перескажи главное из этой страницы в нескольких пунктах.") }
                        TextField("Вопрос о странице", text: $question).onSubmit { send(question) }
                    }
                    .disabled(busy)
                    if busy { ProgressView() }
                    if !answer.isEmpty { Text(answer).textSelection(.enabled) }
                    Button("Удалить ключ", role: .destructive) { KeyStore.write(""); key = "" }
                }
            }
            .navigationTitle("VYRO AI")
        }
    }

    private func send(_ text: String) {
        guard !text.isEmpty, !busy else { return }
        busy = true
        Task { @MainActor in
            var page = ""
            if tab.url != nil {
                page = (try? await tab.webView.evaluateJavaScript("document.body.innerText.slice(0, 30000)") as? String) ?? ""
            }
            answer = await AI.ask(text, page: page, key: key)
            busy = false
        }
    }
}

struct ReaderView: View {
    let tab: Tab
    @State private var title = ""
    @State private var text = "Загрузка…"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(title).font(.title.bold())
                Text(text).font(.system(.body, design: .serif)).lineSpacing(6).textSelection(.enabled)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { await read() }
    }

    @MainActor private func read() async {
        guard let path = Bundle.main.url(forResource: "Readability", withExtension: "js"),
              let library = try? String(contentsOf: path, encoding: .utf8) else { text = "Режим чтения недоступен"; return }
        let script = "(() => { const module = undefined; \(library)\n const a = new Readability(document.cloneNode(true)).parse(); return a ? [a.title || '', a.textContent.replace(/\\n\\s*\\n+/g, '\\n\\n').trim()] : ['', '']; })()"
        let result = try? await tab.webView.evaluateJavaScript(script) as? [String]
        title = result?.first ?? ""
        let body = result?.last ?? ""
        text = body.isEmpty ? "На этой странице не нашлось статьи" : body
    }
}
