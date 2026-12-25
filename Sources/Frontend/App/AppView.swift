import ElementaryUI

/// App shell: module tabs + routed content + footer + global player bar.
///
/// Module state (e.g. the radio player) is owned by `AppServices` and survives tab switches,
/// so playback continues after leaving the radio page.
@View
struct AppView {
    var router: Router
    var theme: ThemeStore
    var radio: RadioStore
    var rooms: RoomStore
    var account: AccountStore

    var body: some View {
        div(.class("flex min-h-screen flex-col bg-white text-zinc-900 dark:bg-ink-900 dark:text-zinc-100")) {
            AppHeader(router: router, theme: theme, account: account)

            main(.class("flex-1")) {
                switch router.current {
                case .radio:
                    RadioPage(store: radio)
                case .rooms:
                    RoomsPage(store: rooms, account: account)
                case .notFound:
                    NotFoundPage()
                }
            }

            AppFooter()

            if radio.currentStation != nil {
                // Reserve space for the fixed bottom player bar
                div(.class("h-24")) {}
            }

            NowPlayingBar(store: radio)

            if let mode = account.dialogMode {
                AuthDialog(account: account, mode: mode)
            }
        }
        .task {
            // App-wide long-running observers: tied to the root view's lifetime,
            // running concurrently as child tasks of a single task group.
            await withDiscardingTaskGroup { group in
                group.addTask { [router] in await router.observeHashChanges() }
                group.addTask { [theme] in await theme.observeSystemScheme() }
                group.addTask { [player = radio.player] in await player.observeEvents() }
                group.addTask { [account] in await account.restoreSession() }
                group.addTask { [account] in await account.observeDismissals() }
            }
        }
    }
}

@View
struct NotFoundPage {
    var body: some View {
        div(.class("mx-auto max-w-6xl px-4 py-24 sm:px-6")) {
            EmptyState(icon: "🧭", title: "Page not found", message: "There is no module at this address. Use the tabs above to navigate.")
        }
    }
}

/// App-level service container, created once at startup.
final class AppServices: @unchecked Sendable {
    let router = Router()
    let theme = ThemeStore()
    let radio: RadioStore
    let rooms: RoomStore
    let account = AccountStore()

    init() {
        let radio = RadioStore()
        self.radio = radio
        rooms = RoomStore(radio: radio)
        // Signing out leaves any room and drops the account's sharing data
        account.onSignedOut = { [rooms] in rooms.signedOut() }
    }
}
