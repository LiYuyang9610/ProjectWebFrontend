import JavaScriptKit

/// A DOM event listener attached to a JS object. Call `remove()` to detach it and release the closure.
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
        closure.release()
    }
}

extension JSObject {
    /// Exposes DOM events as an `AsyncStream` to be consumed with `for await`.
    /// Listeners are removed when the stream terminates (e.g. the consuming task is cancelled).
    func events(named names: [String]) -> AsyncStream<(name: String, event: JSValue)> {
        AsyncStream(bufferingPolicy: .bufferingNewest(32)) { continuation in
            let listeners = names.map { name in
                JSEventListener(target: self, event: name) { event in
                    continuation.yield((name: name, event: event))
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
