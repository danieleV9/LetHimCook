import Foundation

/// Composition root: the only place that knows the music comes from Spotify.
final class AppModel {
    let isConfigured: Bool
    let session: any MusicSession
    let library: MusicLibrary
    let player: PlayerViewModel

    init(config: SpotifyConfig = .app) {
        let transport = URLSessionTransport()
        let session = SpotifySession(config: config, transport: transport, store: KeychainTokenStore())
        let client = SpotifyAPIClient(session: session, transport: transport)
        isConfigured = config.isConfigured
        self.session = session
        library = SpotifyLibrary(client: client)
        player = PlayerViewModel(player: SpotifyPlayer(client: client))
    }

    func signOut() {
        session.signOut()
        player.reset()
    }
}
