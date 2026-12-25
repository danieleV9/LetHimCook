import Foundation
import Testing
@testable import Sottofondo

@MainActor
struct ViewModelTests {
    private let phone = PlaybackDevice(id: "phone", name: "iPhone", kind: "Smartphone", isActive: false)
    private let computer = PlaybackDevice(id: "mac", name: "Mac", kind: "Computer", isActive: false)

    private func makeViewModel(_ player: MockPlayer) -> PlayerViewModel {
        PlayerViewModel(player: player, sleep: { _ in await Task.yield() })
    }

    /// Runs the polling loop long enough for the retries to finish.
    private func returnToApp(_ viewModel: PlayerViewModel, until done: () -> Bool) async {
        let task = Task { await viewModel.observePlayback() }
        for _ in 0..<1000 where !done() { await Task.yield() }
        task.cancel()
        await task.value
    }

    @Test func playFallsBackToAnAvailablePhone() async {
        let player = MockPlayer()
        player.hasActiveDevice = false
        player.availableDevices = [computer, phone]
        let viewModel = makeViewModel(player)
        await viewModel.play(.tracks(["x"]))
        #expect(player.played.map(\.device) == ["phone"])
        #expect(!viewModel.needsSpotifyApp)
    }

    @Test func requestIsRetriedAfterOpeningSpotify() async {
        let player = MockPlayer()
        player.hasActiveDevice = false
        let viewModel = makeViewModel(player)
        await viewModel.play(.tracks(["x"]))
        #expect(viewModel.needsSpotifyApp)
        #expect(viewModel.error == nil)

        // The device shows up only at the second attempt.
        var attempts = 0
        player.onPlay = { [phone] in
            attempts += 1
            if attempts == 2 { player.availableDevices = [phone] }
        }
        viewModel.willOpenSpotify()
        await returnToApp(viewModel) { !player.played.isEmpty }
        #expect(player.played.map(\.request) == [.tracks(["x"])])
        #expect(viewModel.error == nil)
    }

    @Test func cancelledRequestIsNotRetried() async {
        let player = MockPlayer()
        player.hasActiveDevice = false
        let viewModel = makeViewModel(player)
        await viewModel.play(.resume)
        viewModel.cancelPendingRequest()
        player.hasActiveDevice = true
        await returnToApp(viewModel) { false }
        #expect(player.played.isEmpty)
    }

    @Test func toggleFollowsTheCurrentState() async {
        let player = MockPlayer()
        let viewModel = makeViewModel(player)
        await viewModel.togglePlayback()
        #expect(player.played.map(\.request) == [.resume])

        player.currentState = PlaybackState(track: nil, isPlaying: true, progress: 0, deviceName: nil, fetchedAt: .now)
        await viewModel.refresh()
        await viewModel.togglePlayback()
        #expect(player.pauseCount == 1)
    }

    @Test func playErrorsAreReported() async {
        let player = MockPlayer()
        player.playError = .premiumRequired
        let viewModel = makeViewModel(player)
        await viewModel.play(.resume)
        #expect(viewModel.error == .premiumRequired)
    }

    @Test func progressIsEstimatedAndCappedAtTheDuration() {
        let start = Date(timeIntervalSince1970: 0)
        let state = PlaybackState(
            track: makeEntry(0).track, isPlaying: true, progress: 90, deviceName: nil, fetchedAt: start
        )
        #expect(state.progress(at: start.addingTimeInterval(5)) == 95)
        #expect(state.progress(at: start.addingTimeInterval(50)) == 100)
    }

    @Test func trackListSkipsEmptyPagesAndStopsAtTheEnd() async {
        var offsets: [Int] = []
        let list = TrackListViewModel { offset in
            offsets.append(offset)
            return offset == 0
                ? Page(items: [], nextOffset: 50)
                : Page(items: [makeEntry(50), makeEntry(51)], nextOffset: nil)
        }
        await list.loadMore()
        await list.loadMore()
        #expect(offsets == [0, 50])
        #expect(!list.hasMore)
        #expect(list.request(startingAt: list.entries[1]) == .tracks(["spotify:track:51"]))
    }

    @Test func playlistRequestUsesTheOriginalPosition() async {
        let list = TrackListViewModel(playlistURI: "p") { _ in Page(items: [makeEntry(3)], nextOffset: nil) }
        await list.loadMore()
        #expect(list.request(startingAt: list.entries[0]) == .playlist(uri: "p", position: 3))
    }

    @Test func trackListCanRetryAfterAnError() async {
        var shouldFail = true
        let list = TrackListViewModel { _ in
            if shouldFail { throw MusicError.offline }
            return Page(items: [makeEntry(0)], nextOffset: nil)
        }
        await list.loadMore()
        #expect(list.error == .offline)
        shouldFail = false
        await list.loadMore()
        #expect(list.error == nil)
        #expect(list.entries.count == 1)
    }
}
