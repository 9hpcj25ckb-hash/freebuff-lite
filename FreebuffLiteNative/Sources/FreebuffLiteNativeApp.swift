import SwiftUI

@main
struct FreebuffLiteNativeApp: App {
    @StateObject private var app = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, app.user != nil {
                app.refreshCloudIfStale()
            }
        }
    }
}
