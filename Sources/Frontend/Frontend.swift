import ElementaryUI
import JavaScriptEventLoop

@main
struct Frontend {
    static func main() {
        // Run Swift concurrency (async/await, Task, Task.sleep) on the browser event loop. Must happen first.
        JavaScriptEventLoop.installGlobalExecutor()

        let services = AppServices()
        Application(AppView(router: services.router, theme: services.theme, radio: services.radio, rooms: services.rooms, account: services.account))
            .mount(in: "#app")
    }
}
