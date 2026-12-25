import Foundation

struct SpotifyLibrary: MusicLibrary {
    let client: SpotifyAPIClient

    func playlists() async throws -> [Playlist] {
        var result: [Playlist] = []
        var offset: Int? = 0
        while let current = offset {
            let page: PageDTO<PlaylistDTO> = try await client.get("me/playlists", query: paging(current, limit: 50))
            result += page.items.compactMap { $0?.playlist }
            offset = page.nextOffset
        }
        return result
    }

    func tracks(inPlaylist id: String, offset: Int) async throws -> Page<PlaylistEntry> {
        let page: PageDTO<SavedItemDTO> = try await client.get("playlists/\(id)/items", query: paging(offset, limit: 50))
        return entries(page) { $0.content }
    }

    func likedTracks(offset: Int) async throws -> Page<PlaylistEntry> {
        let page: PageDTO<SavedItemDTO> = try await client.get("me/tracks", query: paging(offset, limit: 50))
        return entries(page) { $0.content }
    }

    func searchTracks(_ query: String, offset: Int) async throws -> Page<PlaylistEntry> {
        // 10 is the maximum search page size since February 2026.
        var parameters = paging(offset, limit: 10)
        parameters["q"] = query
        parameters["type"] = "track"
        let result: SearchDTO = try await client.get("search", query: parameters)
        return entries(result.tracks) { $0 }
    }

    private func paging(_ offset: Int, limit: Int) -> [String: String] {
        ["limit": String(limit), "offset": String(offset)]
    }

    /// Drops what cannot be played, keeping the original positions of the rest.
    private func entries<Item>(_ page: PageDTO<Item>, content: (Item) -> TrackDTO?) -> Page<PlaylistEntry> {
        let entries = page.items.enumerated().compactMap { index, item -> PlaylistEntry? in
            guard let dto = item.flatMap(content), dto.isPlayable else { return nil }
            return PlaylistEntry(position: page.offset + index, track: dto.track)
        }
        return Page(items: entries, nextOffset: page.nextOffset)
    }
}
