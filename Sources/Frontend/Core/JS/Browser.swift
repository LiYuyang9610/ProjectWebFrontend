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

    // MARK: - Root element (<html>) classes, used for theming

    private static var rootClassList: JSObject? {
        window.document.object?["documentElement"].object?["classList"].object
    }

    static func hasRootClass(_ name: String) -> Bool {
        rootClassList?.contains!(name).boolean ?? false
    }

    static func setRootClass(_ name: String, enabled: Bool) {
        _ = rootClassList?.toggle!(name, enabled)
    }

    /// Runs `change` with the `theme-transition` class briefly enabled on <html>,
    /// so colors fade instead of snapping (see resources/style.css).
    static func withThemeTransition(_ change: () -> Void) {
        setRootClass("theme-transition", enabled: true)
        change()
        let cleanup = JSClosure { _ in
            setRootClass("theme-transition", enabled: false)
            return .undefined
        }
        _ = window.setTimeout!(cleanup, 250)
    }

    /// `window.matchMedia(query)`, or nil if unsupported.
    static func matchMedia(_ query: String) -> JSObject? {
        guard window["matchMedia"].function != nil else { return nil }
        return window.matchMedia!(query).object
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
