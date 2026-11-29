import Reactivity

/// Maps the location hash to a `Route`; views reading `current` are updated automatically.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class Router: @unchecked Sendable {
    private(set) var current: Route = Route(hash: Browser.hash)

    /// Observes `hashchange` until the calling task is cancelled (driven by the root view's `.task`).
    func observeHashChanges() async {
        for await _ in Browser.window.events(named: ["hashchange"]) {
            let next = Route(hash: Browser.hash)
            guard next != current else { continue }
            current = next
            Browser.scrollToTop()
        }
    }

    func navigate(to route: Route) {
        guard route != current else { return }
        Browser.setHash(route.hash)
    }
}
