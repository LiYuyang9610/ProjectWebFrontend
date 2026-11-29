import ElementaryUI

/// Search field + country dropdown + genre chips.
@View
struct RadioFilterBar {
    var store: RadioStore

    var body: some View {
        div(.class("space-y-4 rounded-2xl bg-white p-4 shadow-sm ring-1 ring-slate-200 sm:p-5")) {
            div(.class("flex flex-col gap-3 sm:flex-row")) {
                div(.class("relative flex-1")) {
                    span(.class("pointer-events-none absolute inset-y-0 left-3 flex items-center text-sm text-slate-400")) { "🔍" }
                    input(
                        .type(.search),
                        .placeholder("Search station names, e.g. BBC, jazz, lofi"),
                        .class("w-full rounded-lg border-0 py-2.5 pl-9 pr-3 text-sm text-slate-900 ring-1 ring-slate-300 placeholder:text-slate-400 focus:ring-2 focus:ring-indigo-500 focus:outline-none")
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
                    .class("inline-flex items-center justify-center gap-2 rounded-lg bg-indigo-600 px-5 py-2.5 text-sm font-semibold text-white shadow-sm hover:bg-indigo-500 disabled:opacity-60")
                ) {
                    if store.isLoading {
                        Spinner()
                    }
                    "Search"
                }
                .onClick { store.submitSearch() }
            }

            div(.class("flex flex-wrap items-center gap-2")) {
                span(.class("mr-1 text-xs font-medium text-slate-500")) { "Genre" }
                for tag in RadioCatalog.tags {
                    TagChip(option: tag, isSelected: store.query.tag == tag.value) {
                        store.toggleTag(tag.value)
                    }
                }
                if !store.query.isEmpty || !store.searchText.isEmpty {
                    button(.type(.button), .class("ml-auto text-xs font-medium text-slate-500 underline-offset-2 hover:text-indigo-600 hover:underline")) {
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
        select(.class("rounded-lg border-0 py-2.5 pl-3 pr-8 text-sm text-slate-900 ring-1 ring-slate-300 focus:ring-2 focus:ring-indigo-500 focus:outline-none")) {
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
            button(.type(.button), .class("rounded-full bg-indigo-600 px-3 py-1 text-xs font-medium text-white shadow-sm")) {
                option.label
            }
            .onClick { action() }
        } else {
            button(.type(.button), .class("rounded-full bg-slate-100 px-3 py-1 text-xs font-medium text-slate-600 hover:bg-slate-200")) {
                option.label
            }
            .onClick { action() }
        }
    }
}
