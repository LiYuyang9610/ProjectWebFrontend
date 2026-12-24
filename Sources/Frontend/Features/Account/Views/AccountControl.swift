import ElementaryUI

/// Header entry: a "Log in" button when signed out, or the user's avatar, which opens a small menu
/// with the username and a log-out button.
@View
struct AccountControl {
    var account: AccountStore

    var body: some View {
        switch account.session {
        case .checking:
            span(.class("block size-9 shrink-0 animate-pulse rounded-full bg-zinc-200 dark:bg-ink-700")) {}
        case .signedOut:
            button(
                .type(.button),
                .class("inline-flex h-9 shrink-0 items-center rounded-lg bg-gradient-to-br from-brand-500 to-fuchsia-500 px-3.5 text-sm font-semibold text-white shadow-md shadow-brand-500/30 transition hover:brightness-110")
            ) { "Log in" }
                .onClick { account.openDialog(.login) }
        case .signedIn(let user):
            div(.id(AccountStore.menuElementID), .class("relative shrink-0")) {
                button(
                    .type(.button),
                    .title("Signed in as \(user.username)"),
                    .class("flex size-9 items-center justify-center rounded-full bg-gradient-to-br from-brand-500 to-fuchsia-500 text-sm font-bold text-white shadow-md shadow-brand-500/30 ring-2 ring-white transition hover:brightness-110 dark:ring-ink-900")
                ) { user.initial }
                    .onClick { account.toggleMenu() }

                if account.isMenuOpen {
                    AccountMenu(account: account, user: user)
                }
            }
        }
    }
}

/// Small popover under the avatar.
@View
struct AccountMenu {
    var account: AccountStore
    var user: UserProfile

    var body: some View {
        div(.class("absolute right-0 top-full z-40 mt-2 w-60 space-y-3 rounded-xl border border-zinc-200 bg-white p-4 shadow-xl shadow-zinc-900/10 dark:border-white/10 dark:bg-ink-850 dark:shadow-black/40")) {
            div(.class("flex items-center gap-3")) {
                span(.class("flex size-10 shrink-0 items-center justify-center rounded-full bg-gradient-to-br from-brand-500 to-fuchsia-500 text-base font-bold text-white")) { user.initial }
                div(.class("min-w-0")) {
                    p(.class("truncate text-sm font-semibold text-zinc-900 dark:text-white")) { user.displayName }
                    p(.class("truncate text-xs text-zinc-500 dark:text-zinc-400")) { "@\(user.username)" }
                }
            }

            if let error = account.menuError {
                p(.class("rounded-lg bg-rose-50 px-3 py-2 text-xs text-rose-700 dark:bg-rose-500/10 dark:text-rose-300")) { error }
            }

            button(
                .type(.button),
                .class("inline-flex w-full items-center justify-center gap-2 rounded-lg border border-zinc-200 px-3 py-2 text-sm font-semibold text-zinc-700 transition hover:border-rose-300 hover:text-rose-600 disabled:cursor-not-allowed disabled:opacity-60 dark:border-white/10 dark:text-zinc-200 dark:hover:border-rose-400/50 dark:hover:text-rose-300")
            ) {
                if account.isLoggingOut {
                    Spinner()
                    "Logging out…"
                } else {
                    "Log out"
                }
            }
            .attributes(.disabled, when: account.isLoggingOut)
            .onClick { account.logout() }
        }
    }
}
