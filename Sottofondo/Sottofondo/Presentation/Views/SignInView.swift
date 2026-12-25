import AuthenticationServices
import SwiftUI

struct SignInView: View {
    let session: any MusicSession
    @State private var isSigningIn = false
    @State private var error: MusicError?
    @Environment(\.webAuthenticationSession) private var webSession

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "headphones")
                .font(.system(size: 72))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(verbatim: "Sottofondo")
                .font(.largeTitle.bold())
            Text("sign_in_message")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            if let error {
                Text(error.message)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            Button {
                Task { await signIn() }
            } label: {
                Text("sign_in_action")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isSigningIn)
        }
        .padding(24)
    }

    private func signIn() async {
        isSigningIn = true
        error = nil
        defer { isSigningIn = false }
        do {
            try await session.signIn { url in
                try await webSession.authenticate(using: url, callbackURLScheme: session.callbackScheme)
            }
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            return
        } catch {
            self.error = error as? MusicError ?? .signInFailed
        }
    }
}
