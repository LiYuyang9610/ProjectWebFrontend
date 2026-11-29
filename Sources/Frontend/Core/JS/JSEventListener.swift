import JavaScriptKit

/// A DOM event listener attached to a JS object. Call `remove()` to detach it.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
final class JSEventListener: @unchecked Sendable {
    private let target: JSObject
    private let eventName: String
    private let closure: JSClosure

    init(target: JSObject, event eventName: String, handler: @escaping (JSValue) -> Void) {
        self.target = target
        self.eventName = eventName
        self.closure = JSClosure { arguments in
            handler(arguments.first ?? .undefined)
            return .undefined
        }
        _ = target.addEventListener!(eventName, closure)
    }

    func remove() {
        _ = target.removeEventListener!(eventName, closure)
    }
}

extension JSObject {
    /// Exposes DOM events as an `AsyncStream` of event names, to be consumed with `for await`.
    /// Listeners are removed when the stream terminates (e.g. the consuming task is cancelled).
    func events(named names: [String]) -> AsyncStream<String> {
        events(named: names) { $0 }
    }

    /// Exposes DOM events as an `AsyncStream`, converting each event name into an element synchronously
    /// inside the JS callback. Returning `nil` from `transform` drops the event.
    ///
    /// Only `Sendable` values cross into the stream; the JS event object itself never leaves the callback.
    func events<Element: Sendable>(
        named names: [String],
        transform: @escaping (String) -> Element?
    ) -> AsyncStream<Element> {
        AsyncStream(bufferingPolicy: .bufferingNewest(32)) { continuation in
            let listeners = names.map { name in
                JSEventListener(target: self, event: name) { _ in
                    if let element = transform(name) {
                        continuation.yield(element)
                    }
                }
            }
            continuation.onTermination = { _ in
                for listener in listeners {
                    listener.remove()
                }
            }
        }
    }
}
