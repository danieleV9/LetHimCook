import Foundation
import Testing
@testable import Sottofondo

@MainActor
struct SpotifySessionTests {
    private let config = SpotifyConfig(clientID: "client", redirectScheme: "test")

    private func query(_ url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    @Test func challengeMatchesTheRFCExample() {
        let pkce = PKCE(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")
        #expect(pkce.challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        #expect(PKCE().verifier.count == 43)
    }

    @Test func signInExchangesTheCodeAndStoresTheTokens() async throws {
        let transport = StubTransport { _ in (200, #"{"access_token":"a","refresh_token":"r","expires_in":3600}"#) }
        let store = MemoryTokenStore()
        let session = SpotifySession(config: config, transport: transport, store: store)
        var challenge: String?

        try await session.signIn { url in
            let sent = query(url)
            challenge = sent["code_challenge"]
            #expect(sent["redirect_uri"] == "test://callback")
            return URL(string: "test://callback?code=c&state=\(sent["state"] ?? "")")!
        }

        #expect(session.isSignedIn)
        #expect(store.tokens?.refreshToken == "r")
        let body = String(data: transport.requests[0].httpBody ?? Data(), encoding: .utf8) ?? ""
        let form = query(URL(string: "x://y?\(body)")!)
        #expect(form["code"] == "c")
        #expect(PKCE(verifier: form["code_verifier"] ?? "").challenge == challenge)
    }

    @Test func signInRejectsAForeignState() async {
        let transport = StubTransport { _ in (200, "{}") }
        let session = SpotifySession(config: config, transport: transport, store: MemoryTokenStore())
        await #expect(throws: MusicError.signInFailed) {
            try await session.signIn { _ in URL(string: "test://callback?code=c&state=wrong")! }
        }
        #expect(transport.requests.isEmpty)
        #expect(!session.isSignedIn)
    }

    @Test func concurrentCallsShareOneRefreshAndKeepTheOldRefreshToken() async throws {
        let transport = StubTransport { _ in (200, #"{"access_token":"new","expires_in":3600}"#) }
        let store = MemoryTokenStore(.expired)
        let session = SpotifySession(config: config, transport: transport, store: store)

        async let first = session.accessToken()
        async let second = session.accessToken()
        let tokens = try await [first, second]

        #expect(tokens == ["new", "new"])
        #expect(transport.requests.count == 1)
        #expect(store.tokens?.refreshToken == "refresh")
    }

    @Test func revokedRefreshTokenSignsOut() async {
        let store = MemoryTokenStore(.expired)
        let session = SpotifySession(
            config: config, transport: StubTransport { _ in (400, #"{"error":"invalid_grant"}"#) }, store: store
        )
        await #expect(throws: MusicError.notAuthenticated) { try await session.accessToken() }
        #expect(!session.isSignedIn)
        #expect(store.tokens == nil)
    }

    @Test func serverErrorDuringRefreshKeepsTheUserSignedIn() async {
        let session = SpotifySession(
            config: config, transport: StubTransport { _ in (503, "") }, store: MemoryTokenStore(.expired)
        )
        await #expect(throws: MusicError.unexpected) { try await session.accessToken() }
        #expect(session.isSignedIn)
    }
}
