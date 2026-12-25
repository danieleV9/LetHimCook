import Foundation
import Observation

@Observable
final class PlayerViewModel {
    private(set) var state: PlaybackState?
    private(set) var devices: [PlaybackDevice] = []
    /// Set when Spotify is not running anywhere: the UI offers to open it.
    var needsSpotifyApp = false
    var error: MusicError?

    @ObservationIgnored private var pendingRequest: PlaybackRequest?
    @ObservationIgnored private var isWaitingForSpotify = false
    private let player: MusicPlayer
    private let sleep: @MainActor (Duration) async throws -> Void

    init(
        player: MusicPlayer,
        sleep: @escaping @MainActor (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.player = player
        self.sleep = sleep
    }

    /// Polls the playback state until the task is cancelled.
    func observePlayback() async {
        await retryPendingRequest()
        while !Task.isCancelled {
            await refresh()
            try? await sleep(.seconds(5))
        }
    }

    /// Background refresh: a failure keeps the last known state and stays silent.
    func refresh() async {
        if let new = try? await player.state() {
            state = new
        }
    }

    func play(_ request: PlaybackRequest) async {
        await perform { [self] in
            do {
                try await start(request)
            } catch MusicError.noActiveDevice {
                pendingRequest = request
                needsSpotifyApp = true
            }
        }
    }

    func togglePlayback() async {
        if state?.isPlaying == true {
            await perform { [player] in try await player.pause() }
        } else {
            await play(.resume)
        }
    }

    func skipToNext() async {
        await perform { [player] in try await player.skipToNext() }
    }

    func skipToPrevious() async {
        await perform { [player] in try await player.skipToPrevious() }
    }

    func seek(to position: TimeInterval) async {
        await perform { [player] in try await player.seek(to: position) }
    }

    func loadDevices() async {
        do {
            devices = try await player.devices()
        } catch {
            report(error)
        }
    }

    func transfer(to device: PlaybackDevice) async {
        await perform { [player] in try await player.transfer(to: device.id) }
        await loadDevices()
    }

    /// Call right before opening the Spotify app: the request that failed is
    /// tried again when the user comes back.
    func willOpenSpotify() {
        isWaitingForSpotify = true
    }

    func cancelPendingRequest() {
        guard !isWaitingForSpotify else { return }
        pendingRequest = nil
    }

    func reset() {
        state = nil
        devices = []
        pendingRequest = nil
        isWaitingForSpotify = false
        needsSpotifyApp = false
        error = nil
    }

    private func retryPendingRequest() async {
        guard isWaitingForSpotify, let request = pendingRequest else { return }
        isWaitingForSpotify = false
        pendingRequest = nil
        // Spotify needs a moment to register the phone as an available device.
        for _ in 0..<3 {
            do {
                try await start(request)
                return
            } catch MusicError.noActiveDevice {
                try? await sleep(.seconds(1))
            } catch {
                return report(error)
            }
        }
        report(MusicError.noActiveDevice)
    }

    /// Uses the active device or, if there is none, the first available one,
    /// preferring a phone.
    private func start(_ request: PlaybackRequest) async throws {
        do {
            try await player.play(request, on: nil)
        } catch MusicError.noActiveDevice {
            let available = try await player.devices()
            guard let device = available.first(where: { $0.kind == "Smartphone" }) ?? available.first else {
                throw MusicError.noActiveDevice
            }
            try await player.play(request, on: device.id)
        }
    }

    private func perform(_ action: @MainActor () async throws -> Void) async {
        do {
            try await action()
            // Spotify applies commands with a short delay.
            try await sleep(.milliseconds(400))
        } catch {
            report(error)
        }
        await refresh()
    }

    private func report(_ error: Error) {
        if error is CancellationError { return }
        self.error = error as? MusicError ?? .unexpected
    }
}
