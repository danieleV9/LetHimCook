import CryptoKit
import Foundation

/// Proof Key for Code Exchange (RFC 7636): lets an app sign in without a secret.
nonisolated struct PKCE: Sendable {
    let verifier: String

    init(verifier: String = PKCE.randomString()) {
        self.verifier = verifier
    }

    var challenge: String {
        Self.base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    /// 32 random bytes, encoded as 43 URL-safe characters.
    static func randomString() -> String {
        base64URL(Data((0..<32).map { _ in UInt8.random(in: .min ... .max) }))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
