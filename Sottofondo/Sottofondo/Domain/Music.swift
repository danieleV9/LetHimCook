import Foundation

nonisolated struct Track: Identifiable, Hashable, Sendable {
    let id: String
    let uri: String
    let title: String
    let artists: String
    let album: String
    let artworkURL: URL?
    let duration: TimeInterval
}

nonisolated struct Playlist: Identifiable, Hashable, Sendable {
    let id: String
    let uri: String
    let name: String
    let owner: String
    let artworkURL: URL?
}

nonisolated struct PlaybackDevice: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let kind: String
    let isActive: Bool
}

nonisolated struct PlaybackState: Equatable, Sendable {
    let track: Track?
    let isPlaying: Bool
    let progress: TimeInterval
    let deviceName: String?
    let fetchedAt: Date

    /// Estimates the position at `date`, so the UI can move between two polls.
    func progress(at date: Date) -> TimeInterval {
        guard isPlaying else { return progress }
        let elapsed = max(0, date.timeIntervalSince(fetchedAt))
        return min(progress + elapsed, track?.duration ?? .greatestFiniteMagnitude)
    }
}

/// What the user asked to listen to.
nonisolated enum PlaybackRequest: Equatable, Sendable {
    /// Continue whatever was playing.
    case resume
    /// Play a playlist, optionally from the item at `position`.
    case playlist(uri: String, position: Int?)
    /// Play these track URIs in order.
    case tracks([String])
}

/// One page of a longer list. `nextOffset` is `nil` on the last page.
nonisolated struct Page<Item: Sendable>: Sendable {
    let items: [Item]
    let nextOffset: Int?
}

nonisolated enum MusicError: Error, Equatable, Sendable {
    case notAuthenticated
    case signInFailed
    case premiumRequired
    case noActiveDevice
    case forbidden
    case rateLimited
    case offline
    case unexpected
}
