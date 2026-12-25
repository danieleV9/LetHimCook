import Foundation
import Observation

@Observable
final class SearchViewModel {
    var query = ""
    /// `nil` until the first search.
    private(set) var results: TrackListViewModel?
    private let library: MusicLibrary
    private let sleep: @MainActor (Duration) async throws -> Void

    init(
        library: MusicLibrary,
        sleep: @escaping @MainActor (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.library = library
        self.sleep = sleep
    }

    /// Run from a task tied to `query`: typing again cancels it during the pause.
    func search() async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            results = nil
            return
        }
        do { try await sleep(.milliseconds(350)) } catch { return }
        let list = TrackListViewModel { [library] offset in
            try await library.searchTracks(text, offset: offset)
        }
        results = list
        await list.loadMore()
    }
}
