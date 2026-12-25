import Foundation

/// Sends authenticated requests to the Spotify Web API and maps its errors.
struct SpotifyAPIClient {
    enum Method: String {
        case get = "GET", put = "PUT", post = "POST"
    }

    let session: SpotifySession
    let transport: HTTPTransport

    func get<Response: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> Response {
        let data = try await send(.get, path, query: query)
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw MusicError.unexpected
        }
    }

    /// Returns the response body, which is empty for a 204.
    @discardableResult
    func send(
        _ method: Method,
        _ path: String,
        query: [String: String] = [:],
        body: (any Encodable)? = nil
    ) async throws -> Data {
        var components = URLComponents(string: "https://api.spotify.com/v1/\(path)")
        if !query.isEmpty {
            components?.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
            // URLComponents leaves "+" as is, but servers read it as a space.
            let encodedQuery = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
            components?.percentEncodedQuery = encodedQuery
        }
        guard let url = components?.url else { throw MusicError.unexpected }
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let token = try await session.accessToken()
        var (data, response) = try await send(request, token: token)
        if response.statusCode == 401 {
            let newToken = try await session.accessToken(rejected: token)
            (data, response) = try await send(request, token: newToken)
        }
        if (200..<300).contains(response.statusCode) { return data }
        throw Self.error(status: response.statusCode, data: data, path: path)
    }

    private func send(_ request: URLRequest, token: String) async throws -> (Data, HTTPURLResponse) {
        var request = request
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return try await transport.send(request)
    }

    private static func error(status: Int, data: Data, path: String) -> MusicError {
        let reason = (try? JSONDecoder().decode(ErrorDTO.self, from: data))?.error.reason
        switch status {
        case 401: return .notAuthenticated
        case 403: return reason == "PREMIUM_REQUIRED" ? .premiumRequired : .forbidden
        case 404 where path.hasPrefix("me/player"): return .noActiveDevice
        case 429: return .rateLimited
        default: return .unexpected
        }
    }
}

private nonisolated struct ErrorDTO: Decodable {
    struct Details: Decodable { let reason: String? }
    let error: Details
}
