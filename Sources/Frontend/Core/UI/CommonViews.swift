import ElementaryUI

// Generic presentational components, independent of any feature.
// Note: Tailwind collects class names by scanning the sources, so class names must be written
// as complete string literals — never build them by concatenation.
//
// Palette (see resources/style.css): `brand-*` vivid purple accent, `ink-*` dark surfaces,
// `zinc-*` neutrals. Every surface defines both a light and a `dark:` variant.

/// Full-width page hero with a soft brand glow and dotted texture (Railway-style).
@View
struct PageHero {
    var eyebrow: String
    var title: String
    var subtitle: String

    var body: some View {
        section(.class("relative overflow-hidden border-b border-zinc-200/80 dark:border-white/10")) {
            div(.class("hero-glow pointer-events-none absolute inset-0")) {}
            div(.class("dot-grid pointer-events-none absolute inset-0")) {}
            div(.class("relative mx-auto max-w-6xl space-y-4 px-4 pb-12 pt-14 sm:px-6 sm:pt-20")) {
                span(.class("inline-flex items-center gap-2 rounded-full border border-brand-200 bg-white/70 px-3 py-1 text-xs font-semibold text-brand-700 backdrop-blur dark:border-brand-400/30 dark:bg-brand-500/10 dark:text-brand-300")) {
                    span(.class("size-1.5 rounded-full bg-brand-500 dark:bg-brand-400")) {}
                    eyebrow
                }
                h1(.class("max-w-3xl text-4xl font-extrabold tracking-tight text-zinc-900 sm:text-5xl dark:text-white")) { title }
                p(.class("max-w-2xl text-base leading-relaxed text-zinc-600 sm:text-lg dark:text-zinc-400")) { subtitle }
            }
        }
    }
}

/// Error banner with a "Retry" button.
@View
struct ErrorBanner {
    var message: String
    var onRetry: () -> Void

    var body: some View {
        div(.class("flex flex-col gap-3 rounded-xl border border-rose-200 bg-rose-50 p-4 text-sm text-rose-700 sm:flex-row sm:items-center sm:justify-between dark:border-rose-500/30 dark:bg-rose-500/10 dark:text-rose-300")) {
            p { message }
            button(
                .type(.button),
                .class("shrink-0 rounded-lg bg-rose-600 px-3 py-1.5 font-semibold text-white shadow-sm transition hover:bg-rose-500")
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
        div(.class("flex flex-col items-center justify-center rounded-2xl border border-dashed border-zinc-300 bg-zinc-50 px-6 py-16 text-center dark:border-white/10 dark:bg-ink-850")) {
            span(.class("text-4xl")) { icon }
            p(.class("mt-4 text-base font-semibold text-zinc-800 dark:text-zinc-100")) { title }
            p(.class("mt-1 max-w-md text-sm text-zinc-500 dark:text-zinc-400")) { message }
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
                div(.class("flex animate-pulse items-center gap-4 rounded-xl border border-zinc-200 bg-white p-3 dark:border-white/10 dark:bg-ink-850")) {
                    div(.class("size-14 rounded-lg bg-zinc-200 dark:bg-ink-700")) {}
                    div(.class("flex-1 space-y-2")) {
                        div(.class("h-4 w-3/4 rounded bg-zinc-200 dark:bg-ink-700")) {}
                        div(.class("h-3 w-1/2 rounded bg-zinc-100 dark:bg-ink-800")) {}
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
