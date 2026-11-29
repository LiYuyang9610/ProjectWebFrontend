import Reactivity

/// Light / dark theme state.
///
/// - Starts from the class set by the inline script in index.html (i.e. the system preference).
/// - Follows system changes until the user toggles manually; after that the manual choice wins.
/// - In-memory only: nothing is persisted, so a reload falls back to the system preference.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class ThemeStore: @unchecked Sendable {
    private(set) var isDark: Bool = Browser.hasRootClass("dark")
    private var followsSystem = true

    func toggle() {
        followsSystem = false
        apply(dark: !isDark)
    }

    /// Observes the system color scheme until the calling task is cancelled (driven by the root view's `.task`).
    func observeSystemScheme() async {
        guard let query = Browser.matchMedia("(prefers-color-scheme: dark)") else { return }
        for await _ in query.events(named: ["change"]) {
            guard followsSystem else { continue }
            apply(dark: query["matches"].boolean ?? false)
        }
    }

    private func apply(dark: Bool) {
        guard dark != isDark else { return }
        isDark = dark
        Browser.withThemeTransition {
            Browser.setRootClass("dark", enabled: dark)
        }
    }
}
