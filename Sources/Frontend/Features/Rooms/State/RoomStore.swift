#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import Reactivity

/// State of the shared-room module. For now it only runs backend diagnostics (dev mode only).
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class RoomStore: @unchecked Sendable {
    /// Backend endpoints that can be tested from the page.
    enum DiagnosticCheck: CaseIterable, Hashable, Sendable {
        case ping
        case database
        case iceServers

        var title: String {
            switch self {
            case .ping: return "Backend connectivity"
            case .database: return "Database connection"
            case .iceServers: return "ICE servers (STUN / TURN)"
            }
        }

        /// Shown in the panel, e.g. "GET /api/room/ping"
        func requestLine(sessionID: String) -> String {
            switch self {
            case .ping: return "GET \(RoomAPI.basePath)/ping"
            case .database: return "GET \(RoomAPI.basePath)/db/db-check"
            case .iceServers: return "GET \(RoomAPI.iceServersPath(sessionID: sessionID))"
            }
        }

        var buttonLabel: String {
            switch self {
            case .ping: return "Ping"
            case .database: return "Check"
            case .iceServers: return "Fetch"
            }
        }
    }

    /// A check that got a response (any status code).
    struct CheckResult: Equatable, Sendable {
        let status: Int
        let statusText: String
        /// Pretty-printed when the body is JSON, otherwise the raw text
        let body: String
        let isSuccess: Bool
        let durationMs: Int
    }

    enum CheckState: Equatable, Sendable {
        case idle
        case loading
        case responded(CheckResult)
        /// No response at all (network error, timeout…)
        case failed(message: String, durationMs: Int)
    }

    /// Dev mode: the page URL has `?dev` in its query (before the hash), e.g. `https://host/?dev#/rooms`.
    /// Read once at startup; changing the query reloads the page anyway. Tab links only change the
    /// hash, so the flag stays on while navigating.
    let isDevMode = Browser.hasQueryParameter("dev")

    /// Identifies this page session to the backend (e.g. the `uuid` of `/api/room/ice-servers`).
    /// Generated once per page load and kept only in memory: a reload starts a new session.
    let sessionID = UUID().uuidString.lowercased()

    /// WebSocket echo test (dev mode)
    let socketTest = EchoSocketTester()

    /// Checks never run yet are absent (idle).
    private(set) var checkStates: [DiagnosticCheck: CheckState] = [:]

    private let api = RoomAPI()
    /// One task per check: re-running a check cancels its request still in flight, others are unaffected
    private let checkTasks = Dictionary(uniqueKeysWithValues: DiagnosticCheck.allCases.map { ($0, LatestTask()) })

    func state(of check: DiagnosticCheck) -> CheckState {
        checkStates[check] ?? .idle
    }

    func requestLine(for check: DiagnosticCheck) -> String {
        check.requestLine(sessionID: sessionID)
    }

    func isRunning(_ check: DiagnosticCheck) -> Bool {
        state(of: check) == .loading
    }

    func run(_ check: DiagnosticCheck) {
        checkStates[check] = .loading
        checkTasks[check]?.run { await self.perform(check) }
    }

    private func perform(_ check: DiagnosticCheck) async {
        let start = Browser.now()
        func elapsed() -> Int { Int((Browser.now() - start).rounded()) }

        do {
            let response = try await request(for: check)
            checkStates[check] = .responded(
                CheckResult(
                    status: response.status,
                    statusText: response.statusText,
                    body: Browser.prettyJSON(response.body) ?? response.body,
                    isSuccess: response.isSuccess,
                    durationMs: elapsed()
                )
            )
        } catch is CancellationError {
            // Superseded by a newer run of the same check, which owns its state
        } catch let error as HTTPError {
            checkStates[check] = .failed(message: error.message, durationMs: elapsed())
        } catch {
            checkStates[check] = .failed(message: "Request failed", durationMs: elapsed())
        }
    }

    private func request(for check: DiagnosticCheck) async throws -> HTTPResponse {
        switch check {
        case .ping: return try await api.ping()
        case .database: return try await api.checkDatabase()
        case .iceServers: return try await api.iceServers(sessionID: sessionID)
        }
    }
}
