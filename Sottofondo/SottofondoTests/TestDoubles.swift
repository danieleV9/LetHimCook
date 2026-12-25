import Foundation
@testable import Sottofondo

/// Answers each request through a closure and records what was sent.
final class StubTransport: HTTPTransport {
    private(set) var requests: [URLRequest] = []
    private let handler: (URLRequest) -> (Int, String)

    init(_ handler: @escaping (URLRequest) -> (Int, String)) {
        self.handler = handler
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        await Task.yield()
        let (status, body) = handler(request)
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), response)
    }
}

final class MemoryTokenStore: TokenStore {
    var tokens: AuthTokens?

    init(_ tokens: AuthTokens? = nil) { self.tokens = tokens }
    func load() -> AuthTokens? { tokens }
    func save(_ tokens: AuthTokens) { self.tokens = tokens }
    func clear() { tokens = nil }
}

final class MockPlayer: MusicPlayer {
    var currentState: PlaybackState?
    var availableDevices: [PlaybackDevice] = []
    var hasActiveDevice = true
    var playError: MusicError?
    /// Runs before every `play`, to change the world between attempts.
    var onPlay: (() -> Void)?
    private(set) var played: [(request: PlaybackRequest, device: String?)] = []
    private(set) var pauseCount = 0

    func state() async throws -> PlaybackState? { currentState }
    func devices() async throws -> [PlaybackDevice] { availableDevices }

    func play(_ request: PlaybackRequest, on deviceID: String?) async throws {
        onPlay?()
        if let playError { throw playError }
        if deviceID == nil, !hasActiveDevice { throw MusicError.noActiveDevice }
        played.append((request, deviceID))
    }

    func pause() async throws { pauseCount += 1 }
    func skipToNext() async throws {}
    func skipToPrevious() async throws {}
    func seek(to position: TimeInterval) async throws {}
    func transfer(to deviceID: String) async throws {}
}

extension AuthTokens {
    static let fresh = AuthTokens(accessToken: "old", refreshToken: "refresh", expiresAt: .distantFuture)
    static let expired = AuthTokens(accessToken: "old", refreshToken: "refresh", expiresAt: .distantPast)
}

func makeEntry(_ position: Int) -> PlaylistEntry {
    PlaylistEntry(position: position, track: Track(
        id: "\(position)", uri: "spotify:track:\(position)", title: "T\(position)",
        artists: "A", album: "B", artworkURL: nil, duration: 100
    ))
}
