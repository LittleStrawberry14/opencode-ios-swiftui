import SwiftUI

@main
struct OpenCodeApp: App {
    @State private var app = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .onOpenURL { url in
                    app.handleIncomingURL(url)
                }
        }
    }
}
