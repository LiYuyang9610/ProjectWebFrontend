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

    static func scrollToTop() {
        _ = window.scrollTo!(0, 0)
    }

    /// Safari and every iOS browser (all run on WebKit): WebKit in the user agent without Chromium.
    static var isWebKitOnly: Bool {
        let userAgent = window.navigator.object?["userAgent"].string ?? ""
        return userAgent.contains("AppleWebKit") && !userAgent.contains("Chrome") && !userAgent.contains("Chromium")
    }

    static var prefersReducedMotion: Bool {
        matchMedia("(prefers-reduced-motion: reduce)")?["matches"].boolean == true
    }

    /// Absolute WebSocket URL for a same-origin `path`: `wss://` on HTTPS pages, `ws://` otherwise.
    static func webSocketURL(path: String) -> String {
        let location = window.location.object
        let scheme = location?["protocol"].string == "https:" ? "wss://" : "ws://"
        return scheme + (location?["host"].string ?? "") + path
    }

    /// `JSON.parse(text)`, or nil if `text` is not valid JSON.
    static func parseJSON(_ text: String) -> JSValue? {
        guard let json = window.JSON.object else { return nil }
        return try? json.throwing.parse!(text)
    }

    /// `JSON.stringify(value)` (objects with `toJSON`, e.g. `RTCIceCandidate`, serialize through it).
    static func stringifyJSON(_ value: JSValue) -> String? {
        window.JSON.object?.stringify?(value).string
    }

    /// An ISO-8601 timestamp in the user's locale and time zone, e.g. "Dec 26, 2026, 6:00 PM";
    /// the input itself when it cannot be parsed.
    static func localDateTime(_ iso: String) -> String {
        guard let date = JSObject.global.Date.function?.new(iso),
            let time = date.getTime?().number, !time.isNaN,
            let options = JSObject.global.Object.function?.new()
        else { return iso }
        options["dateStyle"] = "medium"
        options["timeStyle"] = "short"
        return date.toLocaleString?(JSValue.undefined, options).string ?? iso
    }

    static func element(id: String) -> JSObject? {
        window.document.object?.getElementById?(id).object
    }

    /// Suspends until the next `requestAnimationFrame` callback (paused by the browser in hidden tabs).
    static func nextAnimationFrame() async {
        await withCheckedContinuation { continuation in
            let callback = JSOneshotClosure { _ in
                continuation.resume()
                return .undefined
            }
            _ = window.requestAnimationFrame!(callback)
        }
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
