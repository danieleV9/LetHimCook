import SwiftUI

struct Artwork: View {
    let url: URL?
    let size: CGFloat

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().scaledToFit()
        } placeholder: {
            Rectangle()
                .fill(.quaternary)
                .overlay { Image(systemName: "music.note").foregroundStyle(.secondary) }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size > 100 ? 8 : 4))
        .accessibilityHidden(true)
    }
}

struct ArtworkRow: View {
    let title: String
    let subtitle: String
    let artworkURL: URL?
    var isHighlighted = false

    var body: some View {
        HStack(spacing: 12) {
            Artwork(url: artworkURL, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(isHighlighted ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

struct RetryRow: View {
    let error: MusicError
    let action: () async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(error.message).foregroundStyle(.secondary)
            Button("retry") { Task { await action() } }
        }
    }
}

extension MusicError {
    var message: LocalizedStringKey {
        switch self {
        case .notAuthenticated: "error_not_authenticated"
        case .signInFailed: "error_sign_in_failed"
        case .premiumRequired: "error_premium_required"
        case .noActiveDevice: "error_no_active_device"
        case .forbidden: "error_forbidden"
        case .rateLimited: "error_rate_limited"
        case .offline: "error_offline"
        case .unexpected: "error_unexpected"
        }
    }
}
