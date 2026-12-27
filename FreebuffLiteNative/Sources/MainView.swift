import SwiftUI

/// Main screen: the chat, with a slide-in sidebar drawer from the left and
/// the Settings sheet.
struct MainView: View {
    @EnvironmentObject private var app: AppModel
    @State private var drawerOpen = false

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                ChatScreen(drawerOpen: $drawerOpen)

                if drawerOpen {
                    Color.black.opacity(0.38)
                        .ignoresSafeArea()
                        .transition(.opacity)
                        .onTapGesture { closeDrawer() }

                    SidebarView(close: { closeDrawer() })
                        .frame(width: min(330, geometry.size.width * 0.86))
                        .transition(.move(edge: .leading))
                }
            }
            .animation(.easeOut(duration: 0.22), value: drawerOpen)
        }
        .background(Theme.bg.ignoresSafeArea())
        .sheet(isPresented: $app.showSettings) {
            SettingsView()
                .environmentObject(app)
        }
    }

    private func closeDrawer() {
        withAnimation(.easeOut(duration: 0.22)) { drawerOpen = false }
    }
}
