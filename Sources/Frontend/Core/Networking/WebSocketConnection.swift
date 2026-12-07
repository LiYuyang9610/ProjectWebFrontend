import JavaScriptKit

/// A browser `WebSocket`, with its events exposed as an `AsyncStream` (consume with `for await`).
///
/// - The stream finishes after `.closed`; it is single-consumer.
/// - When the consuming task is cancelled the listeners are removed and the socket is closed,
///   so nothing is left running in the background.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
final class WebSocketConnection: @unchecked Sendable {
    enum Event: Equatable, Sendable {
        case opened
        case message(String)
        /// The browser never exposes error details for security reasons; `.closed` follows.
        case error
        case closed(code: Int, reason: String, wasClean: Bool)
    }

    let url: String
    let events: AsyncStream<Event>
    private let socket: JSObject

    /// Returns nil when WebSockets are unsupported or the URL is invalid (the constructor throws).
    init?(url: String) {
        guard let socketClass = JSObject.global.WebSocket.function,
            let socket = try? socketClass.throws.new(url)
        else { return nil }
        self.url = url
        self.socket = socket

        let (stream, continuation) = AsyncStream<Event>.makeStream(bufferingPolicy: .bufferingNewest(64))
        events = stream

        let listeners = [
            JSEventListener(target: socket, event: "open") { _ in
                continuation.yield(.opened)
            },
            JSEventListener(target: socket, event: "message") { event in
                // Text frames arrive as strings; binary ones (Blob / ArrayBuffer) are only noted
                let data = event.object?["data"]
                continuation.yield(.message(data?.string ?? "[binary message]"))
            },
            JSEventListener(target: socket, event: "error") { _ in
                continuation.yield(.error)
            },
            JSEventListener(target: socket, event: "close") { event in
                let close = event.object
                continuation.yield(
                    .closed(
                        code: Int(close?["code"].number ?? 0),
                        reason: close?["reason"].string ?? "",
                        wasClean: close?["wasClean"].boolean ?? false
                    )
                )
                continuation.finish()
            },
        ]
        let closeOnTermination = UncheckedSendable(socket)
        let listenersToRemove = UncheckedSendable(listeners)
        continuation.onTermination = { _ in
            for listener in listenersToRemove.value {
                listener.remove()
            }
            // No-op if already closed
            _ = closeOnTermination.value.close!()
        }
    }

    /// Sends a text frame. Returns false if the socket is not open.
    @discardableResult
    func send(_ text: String) -> Bool {
        guard socket["readyState"].number == 1 else { return false }  // 1 = OPEN
        _ = socket.send!(text)
        return true
    }

    /// Starts the closing handshake; `.closed` arrives once it completes.
    /// - Parameter code: 1000 (normal closure) or 3000–4999 (application defined).
    func close(code: Int = 1000, reason: String = "") {
        _ = socket.close!(code, reason)
    }
}
