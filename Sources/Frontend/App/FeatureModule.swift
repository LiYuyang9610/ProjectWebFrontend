/// Registry of feature modules; the top tabs are generated from it.
///
/// To add a module: add a case to `Route`, set the entry's `status` to `.available(route)`,
/// and render the module page in `AppView`'s route switch.
struct FeatureModule: Equatable, Sendable {
    enum Status: Equatable, Sendable {
        /// Live
        case available(Route)
        /// Placeholder, not implemented yet (tab is greyed out and not clickable)
        case planned
    }

    let id: String
    let icon: String
    let title: String
    let status: Status

    var route: Route? {
        if case .available(let route) = status { return route }
        return nil
    }

    static let all: [FeatureModule] = [
        FeatureModule(id: "radio", icon: "📻", title: "Radio", status: .available(.radio)),
        FeatureModule(id: "placeholder-1", icon: "🧩", title: "Module 2", status: .planned),
        FeatureModule(id: "placeholder-2", icon: "🧩", title: "Module 3", status: .planned),
    ]
}
