/// Access layer for the radio-browser.info API.
///
/// - The API docs (https://api.radio-browser.info/) advise against hardcoding mirrors: the live list
///   is fetched from `/json/servers` before the first request, and the hardcoded mirrors are only a
///   fallback for that lookup (DNS lookup of `all.api.radio-browser.info` is not possible from a browser).
/// - Mirrors are tried in random order; on network errors or timeouts the client switches to the
///   next mirror and retries.
/// - The service supports CORS, so the browser calls it directly — no backend proxy needed.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
final class RadioBrowserAPI: @unchecked Sendable {
    static let pageSize = 30

    /// Fallback mirrors, verified reachable on 2026-12-02. Used to query `/json/servers`, and as the
    /// mirror list itself if that lookup fails.
    private static let fallbackMirrors: [String] = [
        "https://de1.api.radio-browser.info",
        "https://de2.api.radio-browser.info",
    ]

    private var mirrors = RadioBrowserAPI.fallbackMirrors.shuffled()
    private var mirrorIndex = 0
    private var didDiscoverMirrors = false
    private let http = HTTPClient()
    /// Short timeout so a slow mirror lookup does not hold up the first search for long.
    private let discoveryHTTP = HTTPClient(timeout: .seconds(4))

    /// Searches stations ordered by popularity (click count). With no criteria this is "top stations".
    func searchStations(_ query: RadioSearchQuery, offset: Int) async throws -> [RadioStation] {
        var items = QueryItems()
        items.addIfPresent("name", query.name)
        items.addIfPresent("countrycode", query.countryCode)
        items.addIfPresent("tag", query.tag)
        items.add("order", "clickcount")
        items.add("reverse", "true")
        items.add("hidebroken", "true")
        // https:// streams only (http:// is blocked as mixed content); `isPlayable` double-checks client-side
        items.add("is_https", "true")
        items.add("limit", Self.pageSize)
        items.add("offset", offset)

        let stations = try await request([RadioStation].self, path: "/json/stations/search?" + items.encoded)
        return Self.playableUnique(stations)
    }

    /// Recommended by the official API docs: call `/json/url/{stationuuid}` every time a user starts
    /// playing a station, so its popularity is counted. The result does not affect playback; failures are ignored.
    func reportPlayback(stationID: String) async {
        _ = try? await http.getData(currentMirror + "/json/url/" + QueryItems.encode(stationID))
    }

    // MARK: - Private

    private struct ServerEntry: Decodable, Sendable {
        let name: String
    }

    private var currentMirror: String {
        mirrors[mirrorIndex]
    }

    /// Performs a request, rotating through mirrors on network errors and timeouts.
    private func request<T: Decodable & Sendable>(_ type: T.Type, path: String) async throws -> T {
        await discoverMirrorsIfNeeded()

        var lastError: any Error = HTTPError.network("no server available")
        for _ in 0..<mirrors.count {
            do {
                return try await http.get(type, from: currentMirror + path)
            } catch let error as HTTPError {
                guard Self.isMirrorFailure(error) else { throw error }
                lastError = error
                mirrorIndex = (mirrorIndex + 1) % mirrors.count
            }
        }
        throw lastError
    }

    /// Replaces the fallback list with the live mirror list from `/json/servers`, once.
    /// On failure the fallback list is kept; failures are not retried, except after cancellation.
    private func discoverMirrorsIfNeeded() async {
        guard !didDiscoverMirrors else { return }
        // Set before awaiting so concurrent requests do not start a second lookup.
        didDiscoverMirrors = true

        for mirror in mirrors {
            do {
                let servers = try await discoveryHTTP.get([ServerEntry].self, from: mirror + "/json/servers")
                var seen = Set<String>()
                let discovered = servers
                    .map(\.name)
                    .filter { !$0.isEmpty && seen.insert($0).inserted }
                    .map { "https://" + $0 }
                if !discovered.isEmpty {
                    mirrors = discovered.shuffled()
                    mirrorIndex = 0
                }
                return
            } catch is CancellationError {
                didDiscoverMirrors = false
                return
            } catch {
                continue
            }
        }
    }

    /// Errors that mean "this mirror is unusable, try another one".
    private static func isMirrorFailure(_ error: HTTPError) -> Bool {
        switch error {
        case .network, .timeout: return true
        case .status, .decoding: return false
        }
    }

    private static func playableUnique(_ stations: [RadioStation]) -> [RadioStation] {
        var seen = Set<String>()
        return stations.filter { station in
            station.isPlayable && seen.insert(station.id).inserted
        }
    }
}
