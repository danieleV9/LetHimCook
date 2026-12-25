import Foundation

nonisolated struct AuthTokens: Codable, Equatable, Sendable {
    let accessToken: String
    let refreshToken: String
    let expiresAt: Date
}

protocol TokenStore {
    func load() -> AuthTokens?
    func save(_ tokens: AuthTokens)
    func clear()
}
