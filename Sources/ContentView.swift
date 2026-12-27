import SwiftUI

struct ContentView: View {
    @StateObject private var model = BrowserModel()
    @AppStorage(AppConfig.blockAdsKey) private var blockAds = true
    @State private var showSettings = false

    var body: some View {
        ZStack {
            WebView(model: model, blockAds: blockAds)
                .ignoresSafeArea(.container, edges: .all)
                .overlay(alignment: .top) {
                    if model.isLoading {
                        GeometryReader { proxy in
                            Rectangle()
                                .fill(Color.accentColor)
                                .frame(width: proxy.size.width * max(0.02, model.progress), height: 2)
                        }
                        .frame(height: 2)
                        .allowsHitTesting(false)
                    }
                }

            if let message = model.errorMessage {
                RetryView(message: message) {
                    model.retry()
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)
                    .background(.regularMaterial, in: Circle())
            }
            .accessibilityLabel("Settings")
            .padding(.top, 6)
            .padding(.trailing, 12)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(blockAds: $blockAds)
        }
        .onChange(of: blockAds) { _, _ in
            // Give the rule list a moment to apply, then reload the page.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 800_000_000)
                model.reload()
            }
        }
    }
}

struct RetryView: View {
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
        .background(Color(.systemBackground).opacity(0.9))
    }
}

struct SettingsView: View {
    @Binding var blockAds: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Block ads and trackers", isOn: $blockAds)
                } footer: {
                    Text("Blocks common ad and tracker domains. Turn it off if the site needs those scripts. The page reloads when you change this.")
                }
                Section {
                    Text("Freebuff Lite is an unofficial wrapper for freebuff.com/cloud. It has no analytics and sends no data to any other server.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
