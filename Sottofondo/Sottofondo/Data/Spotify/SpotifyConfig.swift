import Foundation

nonisolated struct SpotifyConfig: Sendable {
    let clientID: String
    let redirectScheme: String

    var redirectURI: String { "\(redirectScheme)://callback" }
    var isConfigured: Bool { !clientID.isEmpty }

    /// Paste here the Client ID of your app from https://developer.spotify.com/dashboard.
    /// It is a public identifier. Never add the Client Secret: PKCE does not need it.
    static let app = SpotifyConfig(clientID: "", redirectScheme: "sottofondo")

    static let scopes = [
        "user-read-playback-state",
        "user-modify-playback-state",
        "user-library-read",
        "playlist-read-private",
        "playlist-read-collaborative"
    ]
}
