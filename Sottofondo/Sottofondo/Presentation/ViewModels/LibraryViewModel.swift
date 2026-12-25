import Foundation
import Observation

@Observable
final class LibraryViewModel {
    private(set) var playlists: [Playlist] = []
    private(set) var isLoading = false
    private(set) var error: MusicError?
    private let library: MusicLibrary

    init(library: MusicLibrary) {
        self.library = library
    }

    func load() async {
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            playlists = try await library.playlists()
        } catch is CancellationError {
            return
        } catch {
            self.error = error as? MusicError ?? .unexpected
        }
    }

    func makeTrackList(for playlist: Playlist) -> TrackListViewModel {
        TrackListViewModel(playlistURI: playlist.uri) { [library] offset in
            try await library.tracks(inPlaylist: playlist.id, offset: offset)
        }
    }

    func makeLikedTrackList() -> TrackListViewModel {
        TrackListViewModel { [library] offset in try await library.likedTracks(offset: offset) }
    }
}
