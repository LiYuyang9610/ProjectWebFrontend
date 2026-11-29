import JavaScriptKit

/// Convenience access to window / location.
enum Browser {
    static var window: JSObject { JSObject.global }

    static var hash: String {
        window.location.object?["hash"].string ?? ""
    }

    static func setHash(_ hash: String) {
        window.location.object?["hash"] = .string(hash)
    }

    /// Whether the page is served over HTTPS (http:// audio streams may be blocked as mixed content).
    static var isSecurePage: Bool {
        window.location.object?["protocol"].string == "https:"
    }

    static func scrollToTop() {
        _ = window.scrollTo!(0, 0)
    }
}

extension JSException {
    /// The JS error's `name`, e.g. "AbortError" or "NotAllowedError".
    var errorName: String? {
        thrownValue.object?["name"].string
    }

    /// The JS error's `message`.
    var errorMessage: String {
        if let message = thrownValue.object?["message"].string, !message.isEmpty {
            return message
        }
        return thrownValue.string ?? description
    }
}
