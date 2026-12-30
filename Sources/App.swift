import SwiftUI

@main
struct VYRObrowserApp: App {
    @StateObject private var store = BrowserStore()

    var body: some Scene {
        WindowGroup {
            BrowserView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .tint(store.accent)
        }
    }
}
