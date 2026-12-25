import SwiftUI

struct LibraryView: View {
    let player: PlayerViewModel
    let onSignOut: () -> Void
    @State private var viewModel: LibraryViewModel

    init(library: MusicLibrary, player: PlayerViewModel, onSignOut: @escaping () -> Void) {
        self.player = player
        self.onSignOut = onSignOut
        _viewModel = State(initialValue: LibraryViewModel(library: library))
    }

    var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    TrackListView(title: String(localized: "liked_songs"), viewModel: viewModel.makeLikedTrackList(), player: player)
                } label: {
                    Label("liked_songs", systemImage: "heart.fill")
                }
                Section("playlists") {
                    ForEach(viewModel.playlists) { playlist in
                        NavigationLink(value: playlist) {
                            ArtworkRow(title: playlist.name, subtitle: playlist.owner, artworkURL: playlist.artworkURL)
                        }
                    }
                    if viewModel.isLoading, viewModel.playlists.isEmpty {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                    if let error = viewModel.error {
                        RetryRow(error: error) { await viewModel.load() }
                    }
                }
            }
            .navigationTitle("tab_library")
            .navigationDestination(for: Playlist.self) { playlist in
                TrackListView(title: playlist.name, viewModel: viewModel.makeTrackList(for: playlist), player: player)
            }
            .toolbar {
                Button("sign_out", systemImage: "rectangle.portrait.and.arrow.right", action: onSignOut)
            }
            .refreshable { await viewModel.load() }
            .task {
                if viewModel.playlists.isEmpty { await viewModel.load() }
            }
        }
    }
}
