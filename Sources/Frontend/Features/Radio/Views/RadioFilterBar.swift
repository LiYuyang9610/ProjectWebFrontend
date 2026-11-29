import ElementaryUI

/// Search field + country dropdown + genre chips.
@View
struct RadioFilterBar {
    var store: RadioStore

    var body: some View {
        div(.class("space-y-4 rounded-2xl border border-zinc-200 bg-white p-4 shadow-sm sm:p-5 dark:border-white/10 dark:bg-ink-850 dark:shadow-none")) {
            div(.class("flex flex-col gap-3 sm:flex-row")) {
                div(.class("relative flex-1")) {
                    span(.class("pointer-events-none absolute inset-y-0 left-3 flex items-center text-sm text-zinc-400")) { "🔍" }
                    input(
                        .type(.search),
                        .placeholder("Search station names, e.g. BBC, jazz, lofi"),
                        .class("w-full rounded-lg border border-zinc-300 bg-white py-2.5 pl-9 pr-3 text-sm text-zinc-900 placeholder:text-zinc-400 focus:border-brand-500 focus:ring-4 focus:ring-brand-500/15 focus:outline-none dark:border-white/10 dark:bg-ink-900 dark:text-zinc-100 dark:placeholder:text-zinc-500 dark:focus:border-brand-400 dark:focus:ring-brand-400/20")
                    )
                    .bindValue(#Binding(store.searchText))
                    .onKeyDown { event in
                        if event.key == "Enter" {
                            store.submitSearch()
                        }
                    }
                }

                CountrySelect(store: store)

                button(
                    .type(.button),
                    .class("inline-flex items-center justify-center gap-2 rounded-lg bg-brand-600 px-5 py-2.5 text-sm font-semibold text-white shadow-md shadow-brand-600/25 transition hover:bg-brand-500 disabled:opacity-60 dark:bg-brand-500 dark:shadow-brand-500/20 dark:hover:bg-brand-400")
                ) {
                    if store.isLoading {
                        Spinner()
                    }
                    "Search"
                }
                .onClick { store.submitSearch() }
            }

            div(.class("flex flex-wrap items-center gap-2")) {
                span(.class("mr-1 text-xs font-semibold uppercase tracking-wider text-zinc-400 dark:text-zinc-500")) { "Genre" }
                for tag in RadioCatalog.tags {
                    TagChip(option: tag, isSelected: store.query.tag == tag.value) {
                        store.toggleTag(tag.value)
                    }
                }
                if !store.query.isEmpty || !store.searchText.isEmpty {
                    button(.type(.button), .class("ml-auto text-xs font-medium text-zinc-500 underline-offset-2 hover:text-brand-600 hover:underline dark:text-zinc-400 dark:hover:text-brand-300")) {
                        "Clear filters"
                    }
                    .onClick { store.resetFilters() }
                }
            }
        }
    }
}

@View
struct CountrySelect {
    var store: RadioStore

    var body: some View {
        select(.class("rounded-lg border border-zinc-300 bg-white py-2.5 pl-3 pr-8 text-sm text-zinc-900 focus:border-brand-500 focus:ring-4 focus:ring-brand-500/15 focus:outline-none dark:border-white/10 dark:bg-ink-900 dark:text-zinc-100 dark:focus:border-brand-400 dark:focus:ring-brand-400/20")) {
            for country in RadioCatalog.countries {
                option(.value(country.value)) { country.label }
                    .attributes(.selected, when: store.query.countryCode == country.value)
            }
        }
        .onInput { event in
            store.selectCountry(event.targetValue ?? "")
        }
    }
}

@View
struct TagChip {
    var option: RadioFilterOption
    var isSelected: Bool
    var action: () -> Void

    var body: some View {
        if isSelected {
            button(.type(.button), .class("rounded-full border border-brand-600 bg-brand-600 px-3 py-1 text-xs font-semibold text-white shadow-sm shadow-brand-600/25 dark:border-brand-500 dark:bg-brand-500")) {
                option.label
            }
            .onClick { action() }
        } else {
            button(.type(.button), .class("rounded-full border border-zinc-200 bg-zinc-50 px-3 py-1 text-xs font-medium text-zinc-600 transition hover:border-brand-300 hover:text-brand-700 dark:border-white/10 dark:bg-white/5 dark:text-zinc-300 dark:hover:border-brand-400/50 dark:hover:text-brand-300")) {
                option.label
            }
            .onClick { action() }
        }
    }
}
