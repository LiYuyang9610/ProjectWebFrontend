import Reactivity

/// State of the shared-room module. For now it only checks connectivity to the room backend.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class RoomStore: @unchecked Sendable {
    /// A ping that got a response (any status code).
    struct PingResult: Equatable, Sendable {
        let status: Int
        let statusText: String
        /// Pretty-printed when the body is JSON, otherwise the raw text
        let body: String
        let isSuccess: Bool
        let durationMs: Int
    }

    enum PingState: Equatable, Sendable {
        case idle
        case loading
        case responded(PingResult)
        /// No response at all (network error, timeout…)
        case failed(message: String, durationMs: Int)
    }

    private(set) var ping: PingState = .idle

    private let api = RoomAPI()
    /// A new ping cancels the one still in flight
    private let pingTask = LatestTask()

    var isPinging: Bool {
        ping == .loading
    }

    func sendPing() {
        ping = .loading
        pingTask.run { await self.performPing() }
    }

    private func performPing() async {
        let start = Browser.now()
        func elapsed() -> Int { Int((Browser.now() - start).rounded()) }

        do {
            let response = try await api.ping()
            ping = .responded(
                PingResult(
                    status: response.status,
                    statusText: response.statusText,
                    body: Browser.prettyJSON(response.body) ?? response.body,
                    isSuccess: response.isSuccess,
                    durationMs: elapsed()
                )
            )
        } catch is CancellationError {
            // Superseded by a newer ping, which owns the state
        } catch let error as HTTPError {
            ping = .failed(message: error.message, durationMs: elapsed())
        } catch {
            ping = .failed(message: "Request failed", durationMs: elapsed())
        }
    }
}
