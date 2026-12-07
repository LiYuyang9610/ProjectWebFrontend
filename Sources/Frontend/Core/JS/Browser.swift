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

    /// Whether the page URL's query string (the part before the hash) has `name`, e.g. `?dev` or `?dev=1`.
    static func hasQueryParameter(_ name: String) -> Bool {
        guard let search = window.location.object?["search"].string,
            let paramsClass = JSObject.global.URLSearchParams.function
        else { return false }
        return paramsClass.new(search).has?(name).boolean ?? false
    }

    /// Absolute WebSocket URL for a same-origin `path`: `wss://` on HTTPS pages, `ws://` otherwise.
    static func webSocketURL(path: String) -> String {
        let location = window.location.object
        let scheme = location?["protocol"].string == "https:" ? "wss://" : "ws://"
        return scheme + (location?["host"].string ?? "") + path
    }

    /// Local time of day, e.g. "14:03:27.512" (for log lines).
    static func timeOfDay() -> String {
        guard let date = JSObject.global.Date.function?.new() else { return "" }
        func padded(_ value: JSValue, width: Int) -> String {
            let digits = String(Int(value.number ?? 0))
            return String(repeating: "0", count: max(0, width - digits.count)) + digits
        }
        let hours = padded(date.getHours!(), width: 2)
        let minutes = padded(date.getMinutes!(), width: 2)
        let seconds = padded(date.getSeconds!(), width: 2)
        let milliseconds = padded(date.getMilliseconds!(), width: 3)
        return "\(hours):\(minutes):\(seconds).\(milliseconds)"
    }

    /// High-resolution timestamp in milliseconds (`performance.now()`), for measuring durations.
    static func now() -> Double {
        window.performance.object?.now?().number ?? 0
    }

    /// `text` re-indented with 2 spaces if it is JSON, otherwise nil.
    static func prettyJSON(_ text: String) -> String? {
        guard !text.isEmpty, let json = window.JSON.object,
            let parsed = try? json.throwing.parse!(text)
        else { return nil }
        return json.stringify?(parsed, JSValue.null, 2).string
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
