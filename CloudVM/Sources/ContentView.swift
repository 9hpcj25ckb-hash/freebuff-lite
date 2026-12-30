import SwiftUI

struct ContentView: View {
    @StateObject private var model = BrowserModel()

    var body: some View {
        ZStack {
            // Black fills the whole screen, including the safe areas.
            Color.black
                .ignoresSafeArea()

            // The web view fills the usable screen area and respects the
            // safe areas. The page has its own top bar, so it must start
            // below the status bar.
            WebView(model: model)

            if let message = model.errorMessage {
                RetryView(message: message) {
                    model.retry()
                }
                .ignoresSafeArea()
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct RetryView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Can't load the page")
                .font(.headline)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Try again", action: retry)
                .buttonStyle(.borderedProminent)
        }
        .padding(24)
        .frame(maxWidth: 340)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.88))
    }
}
