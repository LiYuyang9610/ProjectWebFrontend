import ElementaryUI

/// Top bar: brand + module tabs + theme toggle + account (log in / avatar menu).
@View
struct AppHeader {
    var router: Router
    var theme: ThemeStore
    var account: AccountStore

    var body: some View {
        header(.class("sticky top-0 z-30 border-b border-zinc-200/80 bg-white/80 backdrop-blur-md dark:border-white/10 dark:bg-ink-900/80")) {
            div(.class("mx-auto flex h-16 max-w-6xl items-center gap-4 px-4 sm:gap-6 sm:px-6")) {
                a(.href(Route.defaultRoute.hash), .class("flex shrink-0 items-center gap-2.5")) {
                    span(.class("flex size-8 items-center justify-center rounded-lg bg-gradient-to-br from-brand-500 to-fuchsia-500 text-sm font-extrabold text-white shadow-md shadow-brand-500/30")) { "P" }
                    span(.class("hidden text-[15px] font-semibold tracking-tight text-zinc-900 sm:inline dark:text-white")) { "ProjectWeb" }
                }

                nav(.class("flex min-w-0 flex-1 items-center gap-1 overflow-x-auto")) {
                    for module in FeatureModule.all {
                        ModuleTab(module: module, isActive: module.route == router.current)
                    }
                }

                ThemeToggle(theme: theme)
                AccountControl(account: account)
            }
        }
    }
}

@View
struct ModuleTab {
    var module: FeatureModule
    var isActive: Bool

    var body: some View {
        if let route = module.route {
            if isActive {
                a(.href(route.hash), .class("flex shrink-0 items-center gap-2 rounded-lg bg-brand-50 px-3 py-1.5 text-sm font-semibold text-brand-700 dark:bg-brand-500/15 dark:text-brand-300")) {
                    span { module.icon }
                    span { module.title }
                }
            } else {
                a(.href(route.hash), .class("flex shrink-0 items-center gap-2 rounded-lg px-3 py-1.5 text-sm font-medium text-zinc-600 transition hover:bg-zinc-100 hover:text-zinc-900 dark:text-zinc-400 dark:hover:bg-white/5 dark:hover:text-white")) {
                    span { module.icon }
                    span { module.title }
                }
            }
        } else {
            span(.class("flex shrink-0 cursor-not-allowed items-center gap-2 rounded-lg px-3 py-1.5 text-sm font-medium text-zinc-400 dark:text-zinc-600"), .title("Coming soon")) {
                span(.class("opacity-60")) { module.icon }
                span { module.title }
                span(.class("rounded-full border border-zinc-200 px-1.5 py-px text-[10px] font-medium text-zinc-400 dark:border-white/10 dark:text-zinc-500")) { "Soon" }
            }
        }
    }
}

/// Light / dark switch (in-memory; see `ThemeStore`).
@View
struct ThemeToggle {
    var theme: ThemeStore

    var body: some View {
        button(
            .type(.button),
            .title(theme.isDark ? "Switch to light mode" : "Switch to dark mode"),
            .class("flex size-9 shrink-0 items-center justify-center rounded-lg border border-zinc-200 bg-white text-base text-zinc-600 shadow-sm transition hover:border-brand-300 hover:text-brand-600 dark:border-white/10 dark:bg-ink-800 dark:text-zinc-300 dark:hover:border-brand-400/50 dark:hover:text-brand-300")
        ) {
            if theme.isDark {
                "☀︎"
            } else {
                "☾"
            }
        }
        .onClick { theme.toggle() }
    }
}
