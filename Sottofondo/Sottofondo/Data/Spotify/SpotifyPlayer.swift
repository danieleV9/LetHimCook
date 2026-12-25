import Foundation

/// Controls playback through Spotify Connect. The audio always comes from an
/// official Spotify app (phone, computer, speaker): this app is a remote.
struct SpotifyPlayer: MusicPlayer {
    let client: SpotifyAPIClient

    func state() async throws -> PlaybackState? {
        let data = try await client.send(.get, "me/player", query: ["additional_types": "track,episode"])
        if data.isEmpty { return nil }
        guard let dto = try? JSONDecoder().decode(PlaybackStateDTO.self, from: data) else { throw MusicError.unexpected }
        return PlaybackState(
            track: dto.item?.track,
            isPlaying: dto.isPlaying,
            progress: (dto.progressMs ?? 0) / 1000,
            deviceName: dto.device?.name,
            fetchedAt: Date()
        )
    }

    func devices() async throws -> [PlaybackDevice] {
        let dto: DevicesDTO = try await client.get("me/player/devices")
        return dto.devices.compactMap { device in
            guard let id = device.id, !device.isRestricted else { return nil }
            return PlaybackDevice(id: id, name: device.name, kind: device.type, isActive: device.isActive)
        }
    }

    func play(_ request: PlaybackRequest, on deviceID: String?) async throws {
        let body: PlayBody? = switch request {
        case .resume: nil
        case let .playlist(uri, position): PlayBody(contextURI: uri, offset: position.map { .init(position: $0) })
        case let .tracks(uris): PlayBody(uris: uris)
        }
        try await client.send(.put, "me/player/play", query: deviceID.map { ["device_id": $0] } ?? [:], body: body)
    }

    func pause() async throws {
        try await client.send(.put, "me/player/pause")
    }

    func skipToNext() async throws {
        try await client.send(.post, "me/player/next")
    }

    func skipToPrevious() async throws {
        try await client.send(.post, "me/player/previous")
    }

    func seek(to position: TimeInterval) async throws {
        try await client.send(.put, "me/player/seek", query: ["position_ms": String(Int(position * 1000))])
    }

    func transfer(to deviceID: String) async throws {
        try await client.send(.put, "me/player", body: TransferBody(deviceIDs: [deviceID], play: true))
    }
}
