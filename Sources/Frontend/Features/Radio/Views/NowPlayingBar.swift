import ElementaryUI

/// Global player bar fixed to the bottom of the page; controls the current station from any module.
@View
struct NowPlayingBar {
    var store: RadioStore

    var body: some View {
        if let station = store.currentStation {
            div(.class("fixed inset-x-0 bottom-0 z-40 border-t border-zinc-200 bg-white/90 shadow-[0_-8px_30px_rgba(24,24,27,0.08)] backdrop-blur-md dark:border-white/10 dark:bg-ink-950/90 dark:shadow-[0_-8px_30px_rgba(0,0,0,0.5)]")) {
                // Thin brand gradient accent along the top edge
                div(.class("h-px bg-gradient-to-r from-transparent via-brand-500 to-transparent opacity-70")) {}
                div(.class("mx-auto flex max-w-6xl items-center gap-3 px-4 py-3 sm:gap-4 sm:px-6")) {
                    StationArtwork(station: station, sizeClass: "size-12")
                    NowPlayingInfo(store: store, station: station)
                    // Middle of the bar: live spectrum (CORS streams only; hidden on small screens)
                    div(.class("hidden h-10 min-w-0 flex-1 sm:block")) {
                        if store.player.hasSpectrum {
                            SpectrumView(player: store.player)
                        }
                    }
                    PlayerControls(store: store)
                    VolumeControl(player: store.player)
                }
            }
        }
    }
}

@View
struct NowPlayingInfo {
    var store: RadioStore
    var station: RadioStation

    var body: some View {
        div(.class("min-w-0 flex-1 sm:w-56 sm:flex-none lg:w-72")) {
            div(.class("flex items-center gap-2")) {
                p(.class("truncate text-sm font-semibold text-zinc-900 dark:text-white")) { station.name }
                if !station.homepage.isEmpty {
                    a(
                        .href(station.homepage),
                        .target(.blank),
                        .class("hidden shrink-0 text-xs font-medium text-brand-600 hover:underline sm:inline dark:text-brand-300")
                    ) { "Website ↗" }
                }
            }
            StatusLine(status: store.player.status, hint: store.playbackHint, fallback: station.metaLine)
        }
    }
}

@View
struct StatusLine {
    var status: AudioPlayer.Status
    var hint: String?
    var fallback: String

    var body: some View {
        switch status {
        case .connecting:
            p(.class("truncate text-xs text-brand-600 dark:text-brand-300")) { "Connecting…" }
        case .playing:
            p(.class("truncate text-xs text-emerald-600 dark:text-emerald-400")) { "● Live · \(fallback)" }
        case .paused:
            p(.class("truncate text-xs text-zinc-500 dark:text-zinc-400")) { "Paused · \(fallback)" }
        case .failed(let message):
            p(.class("truncate text-xs text-rose-600 dark:text-rose-400"), .title(hint ?? message)) {
                if let hint {
                    "\(message) (\(hint))"
                } else {
                    message
                }
            }
        case .idle:
            p(.class("truncate text-xs text-zinc-500 dark:text-zinc-400")) { fallback }
        }
    }
}

@View
struct PlayerControls {
    var store: RadioStore

    var body: some View {
        div(.class("flex shrink-0 items-center gap-1 sm:gap-2")) {
            button(
                .type(.button),
                .title("Play / Pause"),
                .class("flex size-11 items-center justify-center rounded-full bg-gradient-to-br from-brand-500 to-fuchsia-500 text-base text-white shadow-lg shadow-brand-500/30 transition hover:brightness-110")
            ) {
                switch store.player.status {
                case .playing:
                    "❚❚"
                case .connecting:
                    Spinner()
                case .paused, .idle, .failed:
                    "▶"
                }
            }
            .onClick { store.togglePlayback() }

            button(
                .type(.button),
                .title("Stop"),
                .class("flex size-9 items-center justify-center rounded-full text-sm text-zinc-500 transition hover:bg-zinc-100 hover:text-zinc-900 dark:text-zinc-400 dark:hover:bg-white/10 dark:hover:text-white")
            ) { "■" }
                .onClick { store.stop() }
        }
    }
}

@View
struct VolumeControl {
    var player: AudioPlayer

    var body: some View {
        label(.class("hidden w-36 shrink-0 items-center gap-2 text-zinc-400 md:flex")) {
            span(.class("text-sm")) { player.volume == 0 ? "🔇" : "🔊" }
            input(
                .type(.range),
                .min(0),
                .max(100),
                .step(1),
                .value(String(player.volume)),
                .class("h-1.5 w-full cursor-pointer accent-brand-600 dark:accent-brand-400")
            )
            .onInput { event in
                if let text = event.targetValue, let value = Int(text) {
                    player.setVolume(value)
                }
            }
        }
    }
}
