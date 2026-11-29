/// Access layer for the radio-browser.info API.
///
/// - The API docs recommend picking a mirror at random: one is chosen at startup and the client
///   switches to the next mirror and retries on network errors.
/// - The service supports CORS, so the browser calls it directly — no backend proxy needed.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
final class RadioBrowserAPI: @unchecked Sendable {
    static let pageSize = 30

    private static let mirrors: [String] = [
        "https://de1.api.radio-browser.info",
        "https://de2.api.radio-browser.info",
        "https://fi1.api.radio-browser.info",
    ]

    private var mirrorIndex = Int.random(in: 0..<RadioBrowserAPI.mirrors.count)
    private let http = HTTPClient()

    /// Searches stations ordered by popularity (click count). With no criteria this is "top stations".
    func searchStations(_ query: RadioSearchQuery, offset: Int) async throws -> [RadioStation] {
        var items = QueryItems()
        items.addIfPresent("name", query.name)
        items.addIfPresent("countrycode", query.countryCode)
        items.addIfPresent("tag", query.tag)
        items.add("order", "clickcount")
        items.add("reverse", "true")
        items.add("hidebroken", "true")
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

    private var currentMirror: String {
        Self.mirrors[mirrorIndex]
    }

    /// Performs a request, rotating through mirrors on network-level errors.
    private func request<T: Decodable & Sendable>(_ type: T.Type, path: String) async throws -> T {
        var lastError: any Error = HTTPError.network("no server available")
        for _ in 0..<Self.mirrors.count {
            do {
                return try await http.get(type, from: currentMirror + path)
            } catch let error as HTTPError {
                guard case .network = error else { throw error }
                lastError = error
                mirrorIndex = (mirrorIndex + 1) % Self.mirrors.count
            }
        }
        throw lastError
    }

    private static func playableUnique(_ stations: [RadioStation]) -> [RadioStation] {
        var seen = Set<String>()
        return stations.filter { station in
            station.isPlayable && seen.insert(station.id).inserted
        }
    }
}
