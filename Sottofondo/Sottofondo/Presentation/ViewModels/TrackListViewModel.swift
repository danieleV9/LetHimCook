import Foundation
import Observation

/// Loads a list of tracks page by page.
@Observable
final class TrackListViewModel {
    // The explicit @MainActor matters: without it, Swift 6.2 passed a corrupted `offset`
    // to the closure (covered by `trackListsRequestTheRightOffsets`).
    typealias Fetch = @MainActor (_ offset: Int) async throws -> Page<PlaylistEntry>

    private(set) var entries: [PlaylistEntry] = []
    private(set) var isLoading = false
    private(set) var error: MusicError?
    private(set) var hasMore = true

    @ObservationIgnored private var nextOffset = 0
    private let playlistURI: String?
    private let fetch: Fetch

    /// - Parameter playlistURI: when set, tapping a track plays the whole playlist from there.
    init(playlistURI: String? = nil, fetch: @escaping Fetch) {
        self.playlistURI = playlistURI
        self.fetch = fetch
    }

    func loadMore() async {
        guard hasMore, !isLoading else { return }
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            let countBefore = entries.count
            // A page can contain only unplayable items: keep going until a row shows up.
            while hasMore, entries.count == countBefore {
                let page = try await fetch(nextOffset)
                entries += page.items
                hasMore = page.nextOffset != nil
                nextOffset = page.nextOffset ?? nextOffset
            }
        } catch is CancellationError {
            return
        } catch {
            self.error = error as? MusicError ?? .unexpected
        }
    }

    func request(startingAt entry: PlaylistEntry) -> PlaybackRequest {
        if let playlistURI { return .playlist(uri: playlistURI, position: entry.position) }
        let uris = entries.drop { $0.position < entry.position }.prefix(100).map(\.track.uri)
        return .tracks(Array(uris))
    }
}
