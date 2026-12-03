import Reactivity

/// State of the radio module. Views only read state from here and call methods on it;
/// they never touch network requests or the audio element directly.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class RadioStore: @unchecked Sendable {
    // MARK: - Search

    /// Bound to the search field; copied into `query` on submit.
    var searchText: String = ""
    private(set) var query = RadioSearchQuery()
    private(set) var stations: [RadioStation] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var canLoadMore = false
    private(set) var errorMessage: String? = nil
    private(set) var hasLoaded = false

    // MARK: - Playback

    private(set) var currentStation: RadioStation? = nil
    let player = AudioPlayer()

    // MARK: - Dependencies & tasks

    private let api = RadioBrowserAPI()
    /// Search / load more: a new operation cancels the previous one
    private let searchTask = LatestTask()
    /// Playback: switching stations cancels the previous play request
    private let playbackTask = LatestTask()
    /// Orders requests so that only the latest one updates state
    private let generations = GenerationCounter()

    // MARK: - Search

    /// Called when the page appears (inside the view's `.task`, cancelled when the page disappears).
    func loadInitialIfNeeded() async {
        guard !hasLoaded, !isLoading else { return }
        await performSearch(reset: true)
    }

    func submitSearch() {
        query.name = searchText.trimmed
        startSearch()
    }

    func selectCountry(_ code: String) {
        guard code != query.countryCode else { return }
        query.countryCode = code
        startSearch()
    }

    func toggleTag(_ tag: String) {
        query.tag = query.tag == tag ? "" : tag
        startSearch()
    }

    func resetFilters() {
        searchText = ""
        query = RadioSearchQuery()
        startSearch()
    }

    func retry() {
        startSearch()
    }

    func loadMore() {
        guard canLoadMore, !isLoading, !isLoadingMore else { return }
        searchTask.run { await self.performSearch(reset: false) }
    }

    private func startSearch() {
        searchTask.run { await self.performSearch(reset: true) }
    }

    private func performSearch(reset: Bool) async {
        let generation = generations.next()
        let offset = reset ? 0 : stations.count
        if reset { isLoading = true } else { isLoadingMore = true }
        errorMessage = nil

        let result: Result<[RadioStation], any Error>
        do {
            result = .success(try await api.searchStations(query, offset: offset))
        } catch {
            result = .failure(error)
        }

        // A newer request exists: let it update the state
        guard generations.isLatest(generation) else { return }
        isLoading = false
        isLoadingMore = false
        // Cancelled (page left or superseded): keep the current data
        if Task.isCancelled { return }

        switch result {
        case .success(let page):
            if reset {
                stations = page
            } else {
                let existing = Set(stations.map(\.id))
                stations += page.filter { !existing.contains($0.id) }
            }
            canLoadMore = page.count >= RadioBrowserAPI.pageSize
            hasLoaded = true
        case .failure(let error as HTTPError):
            errorMessage = error.message
        case .failure(is CancellationError):
            break
        case .failure:
            errorMessage = "Failed to load stations. Please try again later."
        }
    }

    // MARK: - Playback

    func isCurrent(_ station: RadioStation) -> Bool {
        currentStation?.id == station.id
    }

    /// Tapping a station: starts a new station, or toggles play / pause for the current one.
    func select(_ station: RadioStation) {
        if isCurrent(station) {
            togglePlayback()
            return
        }
        currentStation = station
        player.prepareForUserGesture()
        let allowsSpectrum = Self.allowsSpectrum(station)
        playbackTask.run {
            // Playback and the officially recommended play report run concurrently;
            // the task finishes once both are done.
            async let report: Void = self.api.reportPlayback(stationID: station.id)
            await self.player.play(url: station.streamURL, allowsSpectrum: allowsSpectrum)
            await report
        }
    }

    func togglePlayback() {
        guard let station = currentStation else { return }
        switch player.status {
        case .playing, .connecting:
            player.pause()
        case .paused, .failed, .idle:
            // Reload live streams after a pause to jump back to the live position
            player.prepareForUserGesture()
            let allowsSpectrum = Self.allowsSpectrum(station)
            playbackTask.run { await self.player.play(url: station.streamURL, allowsSpectrum: allowsSpectrum) }
        }
    }

    func stop() {
        playbackTask.cancel()
        player.stop()
        currentStation = nil
    }

    /// Safari plays HLS through the system player, which Web Audio cannot tap: routed through the
    /// analyser it would be silent, so HLS stations skip the spectrum on WebKit.
    private static func allowsSpectrum(_ station: RadioStation) -> Bool {
        !(station.isHLS && Browser.isWebKitOnly)
    }

    /// Extra hint shown when playback fails.
    var playbackHint: String? {
        guard let station = currentStation, player.errorMessage != nil else { return nil }
        if station.isHLS {
            return "This station uses HLS, which some browsers cannot play directly"
        }
        return nil
    }
}

/// Request sequence numbers: only the latest request may update state.
final class GenerationCounter: @unchecked Sendable {
    private var current = 0

    func next() -> Int {
        current += 1
        return current
    }

    func isLatest(_ generation: Int) -> Bool {
        generation == current
    }
}
