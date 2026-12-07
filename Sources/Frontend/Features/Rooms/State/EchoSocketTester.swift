#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import Reactivity

/// Dev-mode WebSocket test against `/ws/room`, whose server sends every message back unchanged.
///
/// Connecting sends one test message as soon as the socket opens; while connected, the primary
/// button sends more. Echoes of our own test messages are matched by sequence number to show the
/// round-trip time. The connection stays open until the user (or the server) closes it.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class EchoSocketTester: @unchecked Sendable {
    enum Status: Equatable, Sendable {
        case disconnected
        case connecting
        case connected
        case closing
    }

    struct LogEntry: Identifiable, Equatable, Sendable {
        enum Kind: Equatable, Sendable {
            case info
            case sent
            case received
            case error
        }

        let id: Int
        /// Local time, e.g. "14:03:27.512"
        let time: String
        let kind: Kind
        let text: String
    }

    private(set) var status: Status = .disconnected
    /// Oldest first, capped at `maxLogEntries`
    private(set) var log: [LogEntry] = []

    private static let maxLogEntries = 100

    private let api = RoomAPI()
    /// Consumes the current connection's events
    private let connectionTask = LatestTask()
    @ReactiveIgnored private var connection: WebSocketConnection?
    @ReactiveIgnored private var nextLogID = 0
    @ReactiveIgnored private var nextSequence = 1
    /// `performance.now()` at which each test message was sent, by sequence number
    @ReactiveIgnored private var sentAt: [Int: Double] = [:]

    var canDisconnect: Bool {
        status == .connecting || status == .connected
    }

    /// Primary button: connects when disconnected, sends another test message when connected.
    func connectOrSend() {
        switch status {
        case .disconnected: connect()
        case .connected: sendTestMessage()
        case .connecting, .closing: break
        }
    }

    func disconnect() {
        guard let connection, canDisconnect else { return }
        status = .closing
        append(.info, "Closing…")
        connection.close(code: 1000, reason: "Closed by user")
    }

    func clearLog() {
        log = []
    }

    // MARK: - Private

    private func connect() {
        guard let connection = api.openEchoSocket() else {
            append(.error, "Could not create a WebSocket for \(RoomAPI.echoSocketURL)")
            return
        }
        self.connection = connection
        sentAt = [:]
        status = .connecting
        append(.info, "Connecting to \(connection.url)…")
        connectionTask.run { await self.consume(connection) }
    }

    private func consume(_ connection: WebSocketConnection) async {
        for await event in connection.events {
            guard connection === self.connection else { return }
            handle(event)
        }
        // The stream ended: the socket closed (or the task was cancelled, which closes it)
        if connection === self.connection {
            self.connection = nil
            status = .disconnected
        }
    }

    private func handle(_ event: WebSocketConnection.Event) {
        switch event {
        case .opened:
            status = .connected
            append(.info, "Connected")
            sendTestMessage()
        case .message(let text):
            append(.received, text + roundTripSuffix(for: text))
        case .error:
            append(.error, "WebSocket error (browsers give no details; see the close code that follows)")
        case .closed(let code, let reason, let wasClean):
            let reasonPart = reason.isEmpty ? "" : ", reason: \(reason)"
            let cleanPart = wasClean ? "" : ", not clean"
            append(wasClean ? .info : .error, "Closed (code \(code)\(reasonPart)\(cleanPart))")
        }
    }

    private func sendTestMessage() {
        guard let connection else { return }
        let sequence = nextSequence
        nextSequence += 1
        let text = #"{"type":"echo-test","seq":\#(sequence),"time":"\#(Browser.timeOfDay())"}"#
        if connection.send(text) {
            sentAt[sequence] = Browser.now()
            append(.sent, text)
        } else {
            append(.error, "Not sent: the socket is not open")
        }
    }

    /// "  · round trip 12 ms" when `text` echoes one of our test messages, otherwise empty.
    private func roundTripSuffix(for text: String) -> String {
        struct Echo: Decodable {
            let type: String
            let seq: Int
        }
        guard let echo = try? JSONDecoder().decode(Echo.self, from: Data(text.utf8)),
            echo.type == "echo-test",
            let start = sentAt.removeValue(forKey: echo.seq)
        else { return "" }
        return "  · round trip \(Int((Browser.now() - start).rounded())) ms"
    }

    private func append(_ kind: LogEntry.Kind, _ text: String) {
        log.append(LogEntry(id: nextLogID, time: Browser.timeOfDay(), kind: kind, text: text))
        nextLogID += 1
        if log.count > Self.maxLogEntries {
            log.removeFirst(log.count - Self.maxLogEntries)
        }
    }
}
