import SwiftUI

struct TrackListView: View {
    let title: String
    let player: PlayerViewModel
    @State private var viewModel: TrackListViewModel

    init(title: String, viewModel: TrackListViewModel, player: PlayerViewModel) {
        self.title = title
        self.player = player
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        List {
            TrackRows(viewModel: viewModel, player: player)
        }
        .listStyle(.plain)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if viewModel.entries.isEmpty, !viewModel.hasMore {
                ContentUnavailableView("no_tracks", systemImage: "music.note")
            }
        }
    }
}

/// The rows of a track list, with loading, errors and paging.
struct TrackRows: View {
    let viewModel: TrackListViewModel
    let player: PlayerViewModel

    var body: some View {
        ForEach(viewModel.entries) { entry in
            Button {
                Task { await player.play(viewModel.request(startingAt: entry)) }
            } label: {
                ArtworkRow(
                    title: entry.track.title,
                    subtitle: entry.track.artists,
                    artworkURL: entry.track.artworkURL,
                    isHighlighted: entry.track.uri == player.state?.track?.uri
                )
            }
            .buttonStyle(.plain)
        }
        if let error = viewModel.error {
            RetryRow(error: error) { await viewModel.loadMore() }
        } else if viewModel.hasMore {
            // Appears when the user reaches the end. The id changes with each page,
            // so the task also runs again if the row never leaves the screen.
            ProgressView()
                .frame(maxWidth: .infinity)
                .id(viewModel.entries.count)
                .task { await viewModel.loadMore() }
        }
    }
}
