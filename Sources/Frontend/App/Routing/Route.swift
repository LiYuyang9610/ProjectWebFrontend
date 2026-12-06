/// Site routes.
///
/// Uses hash routing (`#/radio`), so reloads and deep links need no SPA fallback on the server.
/// To add a module: add a case here and register it in `AppView`'s route switch and `FeatureModule.all`.
enum Route: Equatable, Sendable {
    case radio
    case rooms
    case notFound

    /// Module shown by default
    static let defaultRoute: Route = .radio

    init(hash: String) {
        // Ignore any query part in the hash, e.g. "#/radio?x=1"
        let path = hash.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).first.map { String($0) } ?? ""
        switch path {
        case "", "#", "#/":
            self = Route.defaultRoute
        case "#/radio", "#/radio/":
            self = .radio
        case "#/rooms", "#/rooms/":
            self = .rooms
        default:
            self = .notFound
        }
    }

    var hash: String {
        switch self {
        case .radio: return "#/radio"
        case .rooms: return "#/rooms"
        case .notFound: return Route.defaultRoute.hash
        }
    }
}
