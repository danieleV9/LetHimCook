import Foundation
import Testing
@testable import Sottofondo

@MainActor
struct SpotifyAPITests {
    private func makeClient(_ transport: StubTransport) -> SpotifyAPIClient {
        let config = SpotifyConfig(clientID: "client", redirectScheme: "test")
        let session = SpotifySession(config: config, transport: transport, store: MemoryTokenStore(.fresh))
        return SpotifyAPIClient(session: session, transport: transport)
    }

    private func track(_ id: String) -> String {
        """
        {"id":"\(id)","uri":"spotify:track:\(id)","name":"Song \(id)","type":"track","duration_ms":2000,
        "artists":[{"name":"A"},{"name":"B"}],"album":{"name":"Album","images":[{"url":"https://img/1"}]}}
        """
    }

    @Test func refusedTokenIsRefreshedAndTheRequestRetried() async throws {
        let transport = StubTransport { request in
            if request.url?.host == "accounts.spotify.com" { return (200, #"{"access_token":"new","expires_in":3600}"#) }
            return request.value(forHTTPHeaderField: "Authorization") == "Bearer new" ? (204, "") : (401, "")
        }
        try await SpotifyPlayer(client: makeClient(transport)).pause()
        #expect(transport.requests.count == 3)
    }

    @Test func playlistItemsAcceptBothFieldNamesAndKeepPositions() async throws {
        let local = #"{"id":null,"uri":"spotify:local:x","name":"L","duration_ms":1}"#
        let json = """
        {"offset":50,"next":"https://more","items":[
        {"item":\(track("1"))},{"item":null},{"track":\(local)},{"track":\(track("2"))}]}
        """
        let transport = StubTransport { _ in (200, json) }
        let page = try await SpotifyLibrary(client: makeClient(transport)).tracks(inPlaylist: "p", offset: 50)

        #expect(transport.requests[0].url?.path == "/v1/playlists/p/items")
        #expect(page.items.map(\.position) == [50, 53])
        #expect(page.items.first?.track.artists == "A, B")
        #expect(page.items.first?.track.duration == 2)
        #expect(page.nextOffset == 54)
    }

    @Test func playlistsLoadEveryPageAndSkipNulls() async throws {
        let transport = StubTransport { request in
            let isFirst = request.url?.query?.contains("offset=0") == true
            let playlist = #"{"id":"\#(isFirst ? 1 : 2)","uri":"u","name":"P","images":null}"#
            return (200, #"{"offset":\#(isFirst ? 0 : 2),"next":\#(isFirst ? "\"x\"" : "null"),"items":[\#(playlist),null]}"#)
        }
        let playlists = try await SpotifyLibrary(client: makeClient(transport)).playlists()
        #expect(playlists.map(\.id) == ["1", "2"])
    }

    @Test func trackListsRequestTheRightOffsets() async throws {
        let transport = StubTransport { request in
            let isFirst = request.url?.query?.contains("offset=0") == true
            let isSearch = request.url?.path == "/v1/search"
            let item = isSearch ? track("1") : #"{"track":\#(track("1"))}"#
            let page = #"{"offset":\#(isFirst ? 0 : 1),"next":\#(isFirst ? "\"x\"" : "null"),"items":[\#(item)]}"#
            return (200, isSearch ? #"{"tracks":\#(page)}"# : page)
        }
        let library = SpotifyLibrary(client: makeClient(transport))
        let liked = LibraryViewModel(library: library).makeLikedTrackList()
        let search = SearchViewModel(library: library, sleep: { _ in })
        search.query = "q"

        await liked.loadMore()
        await liked.loadMore()
        await search.search()
        await search.results?.loadMore()

        #expect(liked.entries.map(\.position) == [0, 1])
        #expect(search.results?.entries.map(\.position) == [0, 1])
        let offsets = transport.requests.compactMap { request in
            request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
                .queryItems?.first { $0.name == "offset" }?.value
        }
        #expect(offsets == ["0", "1", "0", "1"])
    }

    @Test func searchEncodesTheQueryAndRespectsTheLimit() async throws {
        let transport = StubTransport { _ in (200, #"{"tracks":{"offset":0,"next":null,"items":[]}}"#) }
        _ = try await SpotifyLibrary(client: makeClient(transport)).searchTracks("a+b & c", offset: 0)
        let query = transport.requests[0].url?.query ?? ""
        #expect(query.contains("q=a%2Bb%20%26%20c"))
        #expect(query.contains("limit=10"))
    }

    @Test func playSendsThePlaylistPositionAndDevice() async throws {
        let transport = StubTransport { _ in (204, "") }
        let player = SpotifyPlayer(client: makeClient(transport))
        try await player.play(.playlist(uri: "spotify:playlist:p", position: 7), on: "phone")
        try await player.play(.resume, on: nil)

        let request = transport.requests[0]
        let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
        #expect(request.httpMethod == "PUT")
        #expect(request.url?.query == "device_id=phone")
        #expect(body?["context_uri"] as? String == "spotify:playlist:p")
        #expect((body?["offset"] as? [String: Int]) == ["position": 7])
        #expect(transport.requests[1].httpBody == nil)
    }

    @Test func emptyPlaybackStateIsNil() async throws {
        let state = try await SpotifyPlayer(client: makeClient(StubTransport { _ in (204, "") })).state()
        #expect(state == nil)
    }

    @Test(arguments: [
        (404, "NO_ACTIVE_DEVICE", MusicError.noActiveDevice),
        (403, "PREMIUM_REQUIRED", .premiumRequired),
        (403, "UNKNOWN", .forbidden),
        (429, "", .rateLimited),
        (500, "", .unexpected)
    ])
    func errorsAreMapped(status: Int, reason: String, expected: MusicError) async {
        let transport = StubTransport { _ in (status, #"{"error":{"status":\#(status),"reason":"\#(reason)"}}"#) }
        await #expect(throws: expected) { try await SpotifyPlayer(client: makeClient(transport)).pause() }
    }
}
