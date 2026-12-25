import Foundation

nonisolated struct ImageDTO: Decodable {
    let url: String
}

nonisolated struct TrackDTO: Decodable {
    struct Artist: Decodable { let name: String }
    struct Album: Decodable {
        let name: String?
        let images: [ImageDTO]?
    }

    let id: String?
    let uri: String
    let name: String
    let type: String?
    let artists: [Artist]?
    let album: Album?
    let images: [ImageDTO]?
    let durationMs: Double

    enum CodingKeys: String, CodingKey {
        case id, uri, name, type, artists, album, images
        case durationMs = "duration_ms"
    }

    /// Also covers podcast episodes, which carry their images at the top level.
    var track: Track {
        Track(
            id: id ?? uri,
            uri: uri,
            title: name,
            artists: (artists ?? []).map(\.name).joined(separator: ", "),
            album: album?.name ?? "",
            artworkURL: (album?.images ?? images)?.first.flatMap { URL(string: $0.url) },
            duration: durationMs / 1000
        )
    }

    /// Local files and unavailable items cannot be started through the Web API.
    var isPlayable: Bool { id != nil && uri.hasPrefix("spotify:") && !uri.hasPrefix("spotify:local:") }
}

nonisolated struct OwnerDTO: Decodable {
    let displayName: String?
    enum CodingKeys: String, CodingKey { case displayName = "display_name" }
}

nonisolated struct PlaylistDTO: Decodable {
    let id: String
    let uri: String
    let name: String
    let owner: OwnerDTO?
    let images: [ImageDTO]?

    var playlist: Playlist {
        Playlist(
            id: id,
            uri: uri,
            name: name,
            owner: owner?.displayName ?? "",
            artworkURL: images?.first.flatMap { URL(string: $0.url) }
        )
    }
}

/// An entry of a playlist or of the liked songs. In playlists, Spotify renamed
/// `track` to `item` in February 2026, so both are accepted.
nonisolated struct SavedItemDTO: Decodable {
    let content: TrackDTO?

    private enum CodingKeys: String, CodingKey { case item, track }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // `track` can also be a plain Bool flag, hence the lenient decoding.
        content = (try? container.decodeIfPresent(TrackDTO.self, forKey: .item))
            ?? (try? container.decodeIfPresent(TrackDTO.self, forKey: .track))
    }
}

/// `items` can contain `null` for content that is no longer available.
nonisolated struct PageDTO<Item: Decodable>: Decodable {
    let items: [Item?]
    let offset: Int
    let next: String?

    var nextOffset: Int? { next == nil || items.isEmpty ? nil : offset + items.count }
}

nonisolated struct SearchDTO: Decodable {
    let tracks: PageDTO<TrackDTO>
}

nonisolated struct DeviceDTO: Decodable {
    let id: String?
    let name: String
    let type: String
    let isActive: Bool
    let isRestricted: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, type
        case isActive = "is_active"
        case isRestricted = "is_restricted"
    }
}

nonisolated struct DevicesDTO: Decodable {
    let devices: [DeviceDTO]
}

nonisolated struct PlaybackStateDTO: Decodable {
    let device: DeviceDTO?
    let isPlaying: Bool
    let progressMs: Double?
    let item: TrackDTO?

    enum CodingKeys: String, CodingKey {
        case device, item
        case isPlaying = "is_playing"
        case progressMs = "progress_ms"
    }
}

nonisolated struct PlayBody: Encodable {
    struct Offset: Encodable { let position: Int }
    var contextURI: String?
    var uris: [String]?
    var offset: Offset?

    enum CodingKeys: String, CodingKey {
        case contextURI = "context_uri"
        case uris, offset
    }
}

nonisolated struct TransferBody: Encodable {
    let deviceIDs: [String]
    let play: Bool

    enum CodingKeys: String, CodingKey {
        case deviceIDs = "device_ids"
        case play
    }
}
