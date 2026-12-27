import SwiftUI

@main
struct FreebuffLiteApp: App {
    init() {
        // Small shared HTTP cache: about 8 MB in memory and 64 MB on disk.
        URLCache.shared = URLCache(
            memoryCapacity: 8 * 1024 * 1024,
            diskCapacity: 64 * 1024 * 1024,
            directory: nil
        )
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
