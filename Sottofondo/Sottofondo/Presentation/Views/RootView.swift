import SwiftUI

struct RootView: View {
    let model: AppModel

    var body: some View {
        if !model.isConfigured {
            ContentUnavailableView(
                "setup_title",
                systemImage: "key",
                description: Text("setup_message")
            )
        } else if model.session.isSignedIn {
            MainView(model: model)
        } else {
            SignInView(session: model.session)
        }
    }
}

private struct MainView: View {
    let model: AppModel
    @State private var isPlayerPresented = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    var body: some View {
        @Bindable var player = model.player

        TabView {
            Tab("tab_library", systemImage: "music.note.list") {
                LibraryView(library: model.library, player: player, onSignOut: model.signOut)
            }
            Tab(role: .search) {
                SearchView(library: model.library, player: player)
            }
        }
        .tabViewBottomAccessory {
            MiniPlayerView(player: player) { isPlayerPresented = true }
        }
        .sheet(isPresented: $isPlayerPresented) {
            // Alerts attached behind a sheet would not show, so the sheet has its own.
            PlayerView(player: player)
                .playbackAlerts(player: player, isEnabled: true, openSpotify: openSpotify)
        }
        .playbackAlerts(player: player, isEnabled: !isPlayerPresented, openSpotify: openSpotify)
        .task(id: scenePhase) {
            if scenePhase == .active { await player.observePlayback() }
        }
    }

    private func openSpotify() {
        guard let app = URL(string: "spotify:"),
              let store = URL(string: "https://apps.apple.com/app/id324684580") else { return }
        model.player.willOpenSpotify()
        openURL(app) { accepted in
            if !accepted { openURL(store) }
        }
    }
}

private extension View {
    func playbackAlerts(player: PlayerViewModel, isEnabled: Bool, openSpotify: @escaping () -> Void) -> some View {
        let needsApp = Binding(
            get: { isEnabled && player.needsSpotifyApp },
            set: { if !$0 { player.needsSpotifyApp = false } }
        )
        let hasError = Binding(
            get: { isEnabled && player.error != nil },
            set: { if !$0 { player.error = nil } }
        )
        return self
            .alert("open_spotify_title", isPresented: needsApp) {
                Button("open_spotify_action", action: openSpotify)
                Button("cancel", role: .cancel) { player.cancelPendingRequest() }
            } message: {
                Text("open_spotify_message")
            }
            .alert("error_title", isPresented: hasError, presenting: player.error) { _ in
                Button("ok") {}
            } message: { error in
                Text(error.message)
            }
    }
}
