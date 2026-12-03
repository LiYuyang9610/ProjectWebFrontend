import ElementaryUI

/// Grid of station cards.
@View
struct StationGrid {
    var store: RadioStore
    var stations: [RadioStation]

    var body: some View {
        div(.class("grid gap-3 sm:grid-cols-2 lg:grid-cols-3")) {
            ForEach(stations) { station in
                StationCard(store: store, station: station)
            }
        }
    }
}

/// A single station card; the whole card toggles play / pause.
@View
struct StationCard {
    var store: RadioStore
    var station: RadioStation

    var body: some View {
        if store.isCurrent(station) {
            button(
                .type(.button),
                .title(station.name),
                .class("flex w-full items-center gap-3 rounded-xl border border-brand-500 bg-brand-50 p-3 text-left shadow-lg shadow-brand-500/15 ring-1 ring-brand-500 dark:border-brand-400 dark:bg-brand-500/10 dark:shadow-brand-500/10 dark:ring-brand-400")
            ) {
                StationCardContent(station: station, status: store.player.status, supportsCORS: store.supportsCORS(station))
            }
            .onClick { store.select(station) }
        } else {
            button(
                .type(.button),
                .title("Play \(station.name)"),
                .class("group flex w-full items-center gap-3 rounded-xl border border-zinc-200 bg-white p-3 text-left transition hover:-translate-y-0.5 hover:border-brand-300 hover:shadow-lg hover:shadow-brand-500/10 dark:border-white/10 dark:bg-ink-850 dark:hover:border-brand-400/50 dark:hover:bg-ink-800")
            ) {
                StationCardContent(station: station, status: nil, supportsCORS: store.supportsCORS(station))
            }
            .onClick { store.select(station) }
        }
    }
}

@View
struct StationCardContent {
    var station: RadioStation
    /// Only set for the current station
    var status: AudioPlayer.Status?
    /// Whether the stream supports CORS (checked in the background)
    var supportsCORS: Bool

    var body: some View {
        span(.class("relative shrink-0")) {
            StationArtwork(station: station, sizeClass: "size-14")
            if supportsCORS {
                CORSBadge()
            }
            if let status {
                PlaybackBadge(status: status)
            }
        }
        span(.class("block min-w-0 flex-1")) {
            span(.class("block truncate text-sm font-semibold text-zinc-900 dark:text-zinc-50")) { station.name }
            span(.class("mt-0.5 block truncate text-xs text-zinc-500 dark:text-zinc-400")) { station.metaLine }
            if !station.displayTags.isEmpty {
                span(.class("mt-1.5 flex gap-1 overflow-hidden")) {
                    for tag in station.displayTags {
                        span(.class("truncate rounded-md bg-zinc-100 px-1.5 py-0.5 text-[11px] font-medium text-zinc-600 dark:bg-white/5 dark:text-zinc-400")) { tag }
                    }
                }
            }
        }
    }
}

/// Green check on the artwork's top-right corner: the stream supports CORS.
@View
struct CORSBadge {
    var body: some View {
        span(
            .title("Stream supports CORS"),
            .class("absolute -right-1 -top-1 flex size-5 items-center justify-center rounded-full bg-emerald-500 text-[11px] font-bold leading-none text-white shadow ring-2 ring-white dark:ring-ink-850")
        ) { "✓" }
    }
}

/// Playback status badge on the artwork.
@View
struct PlaybackBadge {
    var status: AudioPlayer.Status

    var body: some View {
        switch status {
        case .failed:
            span(.class("absolute -bottom-1 -right-1 flex size-6 items-center justify-center rounded-full bg-rose-500 text-[11px] font-bold text-white shadow ring-2 ring-white dark:ring-ink-850")) { "!" }
        case .playing:
            span(.class("absolute -bottom-1 -right-1 flex size-6 items-center justify-center rounded-full bg-gradient-to-br from-brand-500 to-fuchsia-500 text-white shadow ring-2 ring-white dark:ring-ink-850")) {
                Equalizer()
            }
        case .connecting:
            span(.class("absolute -bottom-1 -right-1 flex size-6 items-center justify-center rounded-full bg-brand-600 text-white shadow ring-2 ring-white dark:bg-brand-500 dark:ring-ink-850")) {
                Spinner()
            }
        case .paused, .idle:
            span(.class("absolute -bottom-1 -right-1 flex size-6 items-center justify-center rounded-full bg-zinc-700 text-[9px] text-white shadow ring-2 ring-white dark:bg-zinc-500 dark:ring-ink-850")) { "❚❚" }
        }
    }
}

/// Animated equalizer bars shown while playing (animation defined in resources/style.css).
@View
struct Equalizer {
    var body: some View {
        span(.class("flex h-3 items-end gap-[2px]")) {
            span(.class("eq-bar h-full w-[2px] rounded-sm bg-white")) {}
            span(.class("eq-bar eq-bar-2 h-full w-[2px] rounded-sm bg-white")) {}
            span(.class("eq-bar eq-bar-3 h-full w-[2px] rounded-sm bg-white")) {}
        }
    }
}

/// Station artwork: shows the favicon, falling back to the default icon underneath if it fails to load.
@View
struct StationArtwork {
    var station: RadioStation
    var sizeClass: String

    var body: some View {
        span(.class("relative block overflow-hidden rounded-lg bg-gradient-to-br from-brand-100 to-fuchsia-100 ring-1 ring-zinc-200 dark:from-brand-500/20 dark:to-fuchsia-500/10 dark:ring-white/10"), .class(sizeClass)) {
            span(.class("absolute inset-0 flex items-center justify-center text-xl")) { "📻" }
            if station.hasArtwork {
                span(
                    .class("absolute inset-0 block bg-white bg-contain bg-center bg-no-repeat"),
                    .style("background-image: url(\"\(Self.cssEscaped(station.faviconURL))\")")
                ) {}
            }
        }
    }

    /// Removes characters that would break the CSS.
    private static func cssEscaped(_ url: String) -> String {
        String(url.filter { $0 != "\"" && $0 != "\\" && !$0.isNewline })
    }
}
