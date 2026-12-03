#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import JavaScriptKit
import JavaScriptEventLoop

/// Reasons a request can fail.
enum HTTPError: Error, Equatable {
    /// Network error / CORS etc. — no response was received.
    case network(String)
    /// The server returned a non-2xx status code.
    case status(Int)
    /// The request timed out.
    case timeout
    /// The response body could not be decoded.
    case decoding

    var message: String {
        switch self {
        case .network(let detail): return "Network request failed: \(detail)"
        case .status(let code): return "Server returned an error (HTTP \(code))"
        case .timeout: return "The request timed out. Please try again later."
        case .decoding: return "The response data is invalid"
        }
    }
}

/// An async/await HTTP client built on the browser's `fetch`.
///
/// - Cancelling the task aborts the underlying request via `AbortController`.
/// - Timeouts are implemented with structured concurrency via `withTimeout`.
/// Cancellation is thrown as `CancellationError`; every other failure is an `HTTPError`.
struct HTTPClient: Sendable {
    var timeout: Duration = .seconds(12)

    /// GET and decode with `JSONDecoder`.
    func get<T: Decodable & Sendable>(_ type: T.Type, from url: String) async throws -> T {
        let data = try await getData(url)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw HTTPError.decoding
        }
    }

    /// GET and return the raw response body.
    func getData(_ url: String) async throws -> Data {
        do {
            return try await withTimeout(timeout) {
                try await Self.fetch(url)
            }
        } catch is TimeoutError {
            throw HTTPError.timeout
        }
    }

    /// Whether the browser may read `url` cross-origin (the server sends CORS headers) and it answers 2xx.
    ///
    /// Only waits for the response headers, then aborts the request, so endless bodies such as live
    /// audio streams are not downloaded. Network / CORS errors and timeouts yield `false`;
    /// cancellation is thrown as `CancellationError`.
    func isCORSReadable(_ url: String) async throws -> Bool {
        do {
            return try await withTimeout(timeout) {
                try await Self.probeHeaders(url)
            }
        } catch is TimeoutError {
            return false
        } catch is HTTPError {
            return false
        }
    }

    private static func probeHeaders(_ url: String) async throws -> Bool {
        guard let controller = JSObject.global.AbortController.function?.new(),
            let options = JSObject.global.Object.function?.new()
        else {
            throw HTTPError.network("fetch is not supported by this browser")
        }
        options["signal"] = controller["signal"]
        options["mode"] = "cors"
        options["credentials"] = "omit"
        options["cache"] = "no-store"
        let abortController = UncheckedSendable(controller)

        return try await withTaskCancellationHandler {
            try Task.checkCancellation()

            // `fetch` resolves once the headers arrive; a CORS failure rejects it instead.
            let response = try await awaitPromise(JSObject.global.fetch!(url, options))
            // Headers are all we need: stop the (possibly endless) body download.
            _ = abortController.value.abort!()
            return response.object?["ok"].boolean == true
        } onCancel: {
            _ = abortController.value.abort!()
        }
    }

    private static func fetch(_ url: String) async throws -> Data {
        guard let controller = JSObject.global.AbortController.function?.new(),
            let options = JSObject.global.Object.function?.new()
        else {
            throw HTTPError.network("fetch is not supported by this browser")
        }
        options["signal"] = controller["signal"]
        let abortController = UncheckedSendable(controller)

        return try await withTaskCancellationHandler {
            try Task.checkCancellation()

            let response = try await awaitPromise(JSObject.global.fetch!(url, options))
            guard let responseObject = response.object else {
                throw HTTPError.network("invalid response")
            }
            guard responseObject["ok"].boolean == true else {
                throw HTTPError.status(Int(responseObject["status"].number ?? 0))
            }

            let body = try await awaitPromise(responseObject.text!())
            return Data((body.string ?? "").utf8)
        } onCancel: {
            _ = abortController.value.abort!()
        }
    }

    /// Awaits a JS Promise, mapping JS exceptions to `HTTPError` / `CancellationError`.
    private static func awaitPromise(_ value: JSValue) async throws -> JSValue {
        guard let object = value.object, let promise = JSPromise(object) else {
            throw HTTPError.network("invalid Promise")
        }
        do {
            return try await promise.value()
        } catch {
            if Task.isCancelled || error.errorName == "AbortError" {
                throw CancellationError()
            }
            throw HTTPError.network(error.errorMessage)
        }
    }
}

/// URL query builder; names and values are encoded with `encodeURIComponent`.
struct QueryItems {
    private var pairs: [(name: String, value: String)] = []

    mutating func add(_ name: String, _ value: String) {
        pairs.append((name: name, value: value))
    }

    mutating func add(_ name: String, _ value: Int) {
        add(name, String(value))
    }

    /// Adds the item only when the value is non-empty.
    mutating func addIfPresent(_ name: String, _ value: String) {
        guard !value.isEmpty else { return }
        add(name, value)
    }

    var encoded: String {
        pairs
            .map { Self.encode($0.name) + "=" + Self.encode($0.value) }
            .joined(separator: "&")
    }

    static func encode(_ component: String) -> String {
        JSObject.global.encodeURIComponent!(component).string ?? component
    }
}
