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
                .class("flex w-full items-center gap-3 rounded-2xl bg-indigo-50 p-3 text-left shadow-sm ring-2 ring-indigo-500")
            ) {
                StationCardContent(station: station, status: store.player.status)
            }
            .onClick { store.select(station) }
        } else {
            button(
                .type(.button),
                .title("Play \(station.name)"),
                .class("flex w-full items-center gap-3 rounded-2xl bg-white p-3 text-left shadow-sm ring-1 ring-slate-200 transition hover:shadow-md hover:ring-indigo-300")
            ) {
                StationCardContent(station: station, status: nil)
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

    var body: some View {
        span(.class("relative shrink-0")) {
            StationArtwork(station: station, sizeClass: "size-14")
            if let status {
                PlaybackBadge(status: status)
            }
        }
        span(.class("block min-w-0 flex-1")) {
            span(.class("block truncate text-sm font-semibold text-slate-900")) { station.name }
            span(.class("mt-0.5 block truncate text-xs text-slate-500")) { station.metaLine }
            if !station.displayTags.isEmpty {
                span(.class("mt-1.5 flex gap-1 overflow-hidden")) {
                    for tag in station.displayTags {
                        span(.class("truncate rounded bg-slate-100 px-1.5 py-0.5 text-[11px] text-slate-500")) { tag }
                    }
                }
            }
        }
    }
}

/// Playback status badge on the artwork.
@View
struct PlaybackBadge {
    var status: AudioPlayer.Status

    var body: some View {
        span(.class("absolute -bottom-1 -right-1 flex size-6 items-center justify-center rounded-full bg-indigo-600 text-[10px] text-white shadow ring-2 ring-white")) {
            switch status {
            case .playing:
                Equalizer()
            case .connecting:
                Spinner()
            case .failed:
                "!"
            case .paused, .idle:
                "❚❚"
            }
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
        span(.class("relative block overflow-hidden rounded-xl bg-gradient-to-br from-slate-100 to-slate-200 ring-1 ring-slate-200"), .class(sizeClass)) {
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
