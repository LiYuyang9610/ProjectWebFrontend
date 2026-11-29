import ElementaryUI

/// Radio page: hero + filter bar + station list.
@View
struct RadioPage {
    var store: RadioStore

    var body: some View {
        div {
            PageHero(
                eyebrow: "Module · Radio",
                title: "Internet Radio",
                subtitle: "Listen to internet radio stations from around the world. Data provided by radio-browser.info — click any station to start playing."
            )

            div(.class("mx-auto max-w-6xl space-y-6 px-4 py-8 sm:px-6")) {
                RadioFilterBar(store: store)

                if let message = store.errorMessage, store.stations.isEmpty {
                    ErrorBanner(message: message) { store.retry() }
                } else if store.stations.isEmpty && (store.isLoading || !store.hasLoaded) {
                    SkeletonList(rows: 6)
                } else if store.stations.isEmpty {
                    EmptyState(icon: "🔍", title: "No stations found", message: "Try another keyword, or clear the country / genre filters.")
                } else {
                    StationGrid(store: store, stations: store.stations)
                    LoadMoreFooter(store: store)
                }
            }
        }
        .task {
            // Load when the page appears; the task (and its network requests) is cancelled when the page disappears
            await store.loadInitialIfNeeded()
        }
    }
}

@View
struct LoadMoreFooter {
    var store: RadioStore

    var body: some View {
        div(.class("flex flex-col items-center gap-3 pt-2")) {
            if let message = store.errorMessage {
                p(.class("text-sm text-rose-600 dark:text-rose-400")) { message }
            }
            if store.canLoadMore {
                button(
                    .type(.button),
                    .class("inline-flex items-center gap-2 rounded-lg border border-zinc-200 bg-white px-5 py-2 text-sm font-semibold text-zinc-700 shadow-sm transition hover:border-brand-300 hover:text-brand-700 disabled:cursor-not-allowed disabled:opacity-60 dark:border-white/10 dark:bg-ink-800 dark:text-zinc-200 dark:hover:border-brand-400/50 dark:hover:text-brand-300")
                ) {
                    if store.isLoadingMore {
                        Spinner()
                        "Loading…"
                    } else {
                        "Load more"
                    }
                }
                .attributes(.disabled, when: store.isLoadingMore)
                .onClick { store.loadMore() }
            } else {
                p(.class("text-xs text-zinc-400 dark:text-zinc-500")) { "Showing all \(store.stations.count) stations" }
            }
        }
    }
}
