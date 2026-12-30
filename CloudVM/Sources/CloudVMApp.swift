import AVFoundation
import SwiftUI

@main
struct CloudVMApp: App {
    init() {
        // Small shared HTTP cache: about 8 MB in memory and 64 MB on disk.
        URLCache.shared = URLCache(
            memoryCapacity: 8 * 1024 * 1024,
            diskCapacity: 64 * 1024 * 1024,
            directory: nil
        )
        // Let the stream video play its audio even with the silent switch on.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
