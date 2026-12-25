import Foundation
import Observation

/// Signs in with Authorization Code + PKCE and keeps the access token fresh.
@Observable
final class SpotifySession: MusicSession {
    private(set) var isSignedIn: Bool
    var callbackScheme: String { config.redirectScheme }

    @ObservationIgnored private var tokens: AuthTokens?
    @ObservationIgnored private var refreshTask: Task<AuthTokens, Error>?
    private let config: SpotifyConfig
    private let transport: HTTPTransport
    private let store: TokenStore
    private let now: () -> Date

    init(
        config: SpotifyConfig,
        transport: HTTPTransport,
        store: TokenStore,
        now: @escaping () -> Date = { Date() }
    ) {
        self.config = config
        self.transport = transport
        self.store = store
        self.now = now
        let saved = store.load()
        tokens = saved
        isSignedIn = saved != nil
    }

    func signIn(using webSignIn: WebSignIn) async throws {
        let pkce = PKCE()
        let state = PKCE.randomString()
        let callback = try await webSignIn(try authorizeURL(challenge: pkce.challenge, state: state))

        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard value("state") == state, let code = value("code") else { throw MusicError.signInFailed }

        let (data, response) = try await requestToken([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": config.redirectURI,
            "client_id": config.clientID,
            "code_verifier": pkce.verifier
        ])
        guard response.statusCode == 200,
              let dto = try? JSONDecoder().decode(TokenDTO.self, from: data),
              let refreshToken = dto.refreshToken else { throw MusicError.signInFailed }
        update(makeTokens(dto, refreshToken: refreshToken))
    }

    func signOut() {
        refreshTask?.cancel()
        refreshTask = nil
        tokens = nil
        store.clear()
        isSignedIn = false
    }

    /// Returns a valid access token, refreshing it when it is about to expire or
    /// when Spotify has already refused `rejected`.
    func accessToken(rejected: String? = nil) async throws -> String {
        guard let tokens else { throw MusicError.notAuthenticated }
        let isFresh = tokens.expiresAt > now().addingTimeInterval(60)
        if isFresh, tokens.accessToken != rejected { return tokens.accessToken }

        // Concurrent requests share one refresh, since a refresh token may be single use.
        if let refreshTask { return try await refreshTask.value.accessToken }
        let task = Task { try await refresh(tokens) }
        refreshTask = task
        defer { if refreshTask == task { refreshTask = nil } }
        return try await task.value.accessToken
    }

    private func refresh(_ old: AuthTokens) async throws -> AuthTokens {
        let (data, response) = try await requestToken([
            "grant_type": "refresh_token",
            "refresh_token": old.refreshToken,
            "client_id": config.clientID
        ])
        // The user may have signed out while the request was in flight.
        guard tokens == old else { throw MusicError.notAuthenticated }

        switch response.statusCode {
        case 200:
            guard let dto = try? JSONDecoder().decode(TokenDTO.self, from: data) else { throw MusicError.unexpected }
            let new = makeTokens(dto, refreshToken: dto.refreshToken ?? old.refreshToken)
            update(new)
            return new
        case 400, 401:
            // The refresh token was revoked or has expired: a new sign-in is needed.
            signOut()
            throw MusicError.notAuthenticated
        case 429:
            throw MusicError.rateLimited
        default:
            throw MusicError.unexpected
        }
    }

    private func update(_ new: AuthTokens) {
        tokens = new
        store.save(new)
        isSignedIn = true
    }

    private func makeTokens(_ dto: TokenDTO, refreshToken: String) -> AuthTokens {
        AuthTokens(
            accessToken: dto.accessToken,
            refreshToken: refreshToken,
            expiresAt: now().addingTimeInterval(dto.expiresIn)
        )
    }

    private func authorizeURL(challenge: String, state: String) throws -> URL {
        var components = URLComponents(string: "https://accounts.spotify.com/authorize")
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: config.clientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: config.redirectURI),
            URLQueryItem(name: "scope", value: SpotifyConfig.scopes.joined(separator: " ")),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "state", value: state)
        ]
        guard let url = components?.url else { throw MusicError.unexpected }
        return url
    }

    private func requestToken(_ form: [String: String]) async throws -> (Data, HTTPURLResponse) {
        guard let url = URL(string: "https://accounts.spotify.com/api/token") else { throw MusicError.unexpected }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        let body = form
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }
            .joined(separator: "&")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(body.utf8)
        return try await transport.send(request)
    }
}

private nonisolated struct TokenDTO: Decodable {
    let accessToken: String
    let refreshToken: String?
    let expiresIn: TimeInterval

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
    }
}
