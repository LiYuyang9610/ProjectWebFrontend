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

/// A response of any status code, with the body as text.
struct HTTPResponse: Equatable, Sendable {
    let status: Int
    let statusText: String
    let body: String

    var isSuccess: Bool {
        (200..<300).contains(status)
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

    /// GET and return the raw response body; non-2xx responses throw `HTTPError.status`.
    func getData(_ url: String) async throws -> Data {
        let response = try await getResponse(url)
        guard response.isSuccess else {
            throw HTTPError.status(response.status)
        }
        return Data(response.body.utf8)
    }

    /// GET and return the response whatever its status code (e.g. for diagnostics).
    /// Throws only when no response arrives: network / CORS errors, timeout, cancellation.
    func getResponse(_ url: String) async throws -> HTTPResponse {
        try await send(method: "GET", url: url, jsonBody: nil)
    }

    /// POST `body` encoded as JSON and return the response whatever its status code.
    func postResponse<Body: Encodable>(_ url: String, json body: Body) async throws -> HTTPResponse {
        guard let data = try? JSONEncoder().encode(body) else {
            throw HTTPError.network("could not encode the request body")
        }
        return try await send(method: "POST", url: url, jsonBody: String(decoding: data, as: UTF8.self))
    }

    /// POST without a body and return the response whatever its status code.
    func postResponse(_ url: String) async throws -> HTTPResponse {
        try await send(method: "POST", url: url, jsonBody: nil)
    }

    /// Same-origin requests send and store cookies by default (`credentials: "same-origin"`),
    /// so HttpOnly session cookies set by the backend work without any extra option.
    private func send(method: String, url: String, jsonBody: String?) async throws -> HTTPResponse {
        do {
            return try await withTimeout(timeout) {
                try await Self.fetch(method: method, url: url, jsonBody: jsonBody)
            }
        } catch is TimeoutError {
            throw HTTPError.timeout
        }
    }

    private static func fetch(method: String, url: String, jsonBody: String?) async throws -> HTTPResponse {
        guard let controller = JSObject.global.AbortController.function?.new(),
            let options = JSObject.global.Object.function?.new()
        else {
            throw HTTPError.network("fetch is not supported by this browser")
        }
        options["method"] = .string(method)
        options["signal"] = controller["signal"]
        if let jsonBody, let headers = JSObject.global.Object.function?.new() {
            headers["Content-Type"] = .string("application/json; charset=UTF-8")
            options["headers"] = .object(headers)
            options["body"] = .string(jsonBody)
        }
        let abortController = UncheckedSendable(controller)

        return try await withTaskCancellationHandler {
            try Task.checkCancellation()

            let response = try await awaitPromise(JSObject.global.fetch!(url, options))
            guard let responseObject = response.object else {
                throw HTTPError.network("invalid response")
            }
            let body = try await awaitPromise(responseObject.text!())
            return HTTPResponse(
                status: Int(responseObject["status"].number ?? 0),
                statusText: responseObject["statusText"].string ?? "",
                body: body.string ?? ""
            )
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
