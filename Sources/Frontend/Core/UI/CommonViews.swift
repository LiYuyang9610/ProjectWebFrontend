import ElementaryUI

// Generic presentational components, independent of any feature.
// Note: Tailwind collects class names by scanning the sources, so class names must be written
// as complete string literals — never build them by concatenation.

/// Page title block.
@View
struct PageHeading {
    var eyebrow: String
    var title: String
    var subtitle: String

    var body: some View {
        div(.class("space-y-2")) {
            p(.class("text-sm font-semibold uppercase tracking-wider text-indigo-600")) { eyebrow }
            h1(.class("text-3xl font-bold tracking-tight text-slate-900 sm:text-4xl")) { title }
            p(.class("max-w-2xl text-base text-slate-500")) { subtitle }
        }
    }
}

/// Error banner with a "Retry" button.
@View
struct ErrorBanner {
    var message: String
    var onRetry: () -> Void

    var body: some View {
        div(.class("flex flex-col gap-3 rounded-xl border border-red-200 bg-red-50 p-4 text-sm text-red-700 sm:flex-row sm:items-center sm:justify-between")) {
            p { message }
            button(
                .type(.button),
                .class("shrink-0 rounded-lg bg-white px-3 py-1.5 font-medium text-red-700 shadow-sm ring-1 ring-red-200 hover:bg-red-100")
            ) { "Retry" }
                .onClick { onRetry() }
        }
    }
}

/// Empty-state placeholder.
@View
struct EmptyState {
    var icon: String
    var title: String
    var message: String

    var body: some View {
        div(.class("flex flex-col items-center justify-center rounded-2xl border border-dashed border-slate-300 bg-white px-6 py-16 text-center")) {
            span(.class("text-4xl")) { icon }
            p(.class("mt-4 text-base font-semibold text-slate-800")) { title }
            p(.class("mt-1 max-w-md text-sm text-slate-500")) { message }
        }
    }
}

/// Skeleton placeholder shown while a list is loading.
@View
struct SkeletonList {
    var rows: Int

    var body: some View {
        div(.class("grid gap-3 sm:grid-cols-2 lg:grid-cols-3")) {
            ForEach(0..<rows) { _ in
                div(.class("flex animate-pulse items-center gap-4 rounded-2xl bg-white p-4 shadow-sm ring-1 ring-slate-200")) {
                    div(.class("size-14 rounded-xl bg-slate-200")) {}
                    div(.class("flex-1 space-y-2")) {
                        div(.class("h-4 w-3/4 rounded bg-slate-200")) {}
                        div(.class("h-3 w-1/2 rounded bg-slate-100")) {}
                    }
                }
            }
        }
    }
}

/// Inline loading indicator.
@View
struct Spinner {
    var body: some View {
        span(.class("inline-block size-4 animate-spin rounded-full border-2 border-current border-t-transparent")) {}
    }
}
