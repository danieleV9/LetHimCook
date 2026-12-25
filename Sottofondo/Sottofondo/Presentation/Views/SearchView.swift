import SwiftUI

struct SearchView: View {
    let player: PlayerViewModel
    @State private var viewModel: SearchViewModel

    init(library: MusicLibrary, player: PlayerViewModel) {
        self.player = player
        _viewModel = State(initialValue: SearchViewModel(library: library))
    }

    var body: some View {
        NavigationStack {
            List {
                if let results = viewModel.results {
                    TrackRows(viewModel: results, player: player)
                }
            }
            .listStyle(.plain)
            .overlay {
                if let results = viewModel.results {
                    if results.entries.isEmpty, !results.hasMore {
                        ContentUnavailableView.search(text: viewModel.query)
                    }
                } else {
                    ContentUnavailableView("search_prompt", systemImage: "magnifyingglass")
                }
            }
            .navigationTitle("tab_search")
            .searchable(text: $viewModel.query, prompt: "search_placeholder")
            .task(id: viewModel.query) { await viewModel.search() }
        }
    }
}
