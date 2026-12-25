import Foundation

/// Shows the sign-in page at the given URL and returns the callback URL.
typealias WebSignIn = @MainActor (URL) async throws -> URL

protocol MusicSession: AnyObject {
    var isSignedIn: Bool { get }
    var callbackScheme: String { get }
    func signIn(using webSignIn: WebSignIn) async throws
    func signOut()
}

protocol MusicLibrary {
    func playlists() async throws -> [Playlist]
    func tracks(inPlaylist id: String, offset: Int) async throws -> Page<PlaylistEntry>
    func likedTracks(offset: Int) async throws -> Page<PlaylistEntry>
    func searchTracks(_ query: String, offset: Int) async throws -> Page<PlaylistEntry>
}

/// A track with its position in the list it comes from. The position identifies
/// the row, because the same track can appear more than once in a playlist.
nonisolated struct PlaylistEntry: Identifiable, Equatable, Sendable {
    let position: Int
    let track: Track
    var id: Int { position }
}

protocol MusicPlayer {
    /// `nil` when nothing is active on any device.
    func state() async throws -> PlaybackState?
    func devices() async throws -> [PlaybackDevice]
    /// Plays on `deviceID`, or on the active device when it is `nil`.
    func play(_ request: PlaybackRequest, on deviceID: String?) async throws
    func pause() async throws
    func skipToNext() async throws
    func skipToPrevious() async throws
    func seek(to position: TimeInterval) async throws
    func transfer(to deviceID: String) async throws
}
