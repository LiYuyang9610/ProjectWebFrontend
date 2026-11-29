import ElementaryUI

/// Global player bar fixed to the bottom of the page; controls the current station from any module.
@View
struct NowPlayingBar {
    var store: RadioStore

    var body: some View {
        if let station = store.currentStation {
            div(.class("fixed inset-x-0 bottom-0 z-40 border-t border-slate-200 bg-white/95 shadow-[0_-4px_20px_rgba(15,23,42,0.08)] backdrop-blur")) {
                div(.class("mx-auto flex max-w-6xl items-center gap-3 px-4 py-3 sm:gap-4 sm:px-6")) {
                    StationArtwork(station: station, sizeClass: "size-12")
                    NowPlayingInfo(store: store, station: station)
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
        div(.class("min-w-0 flex-1")) {
            div(.class("flex items-center gap-2")) {
                p(.class("truncate text-sm font-semibold text-slate-900")) { station.name }
                if !station.homepage.isEmpty {
                    a(
                        .href(station.homepage),
                        .target(.blank),
                        .class("hidden shrink-0 text-xs text-indigo-600 hover:underline sm:inline")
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
            p(.class("truncate text-xs text-indigo-600")) { "Connecting…" }
        case .playing:
            p(.class("truncate text-xs text-emerald-600")) { "● Live · \(fallback)" }
        case .paused:
            p(.class("truncate text-xs text-slate-500")) { "Paused · \(fallback)" }
        case .failed(let message):
            p(.class("truncate text-xs text-red-600"), .title(hint ?? message)) {
                if let hint {
                    "\(message) (\(hint))"
                } else {
                    message
                }
            }
        case .idle:
            p(.class("truncate text-xs text-slate-500")) { fallback }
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
                .class("flex size-11 items-center justify-center rounded-full bg-indigo-600 text-base text-white shadow-md hover:bg-indigo-500")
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
                .class("flex size-9 items-center justify-center rounded-full text-sm text-slate-500 hover:bg-slate-100 hover:text-slate-800")
            ) { "■" }
                .onClick { store.stop() }
        }
    }
}

@View
struct VolumeControl {
    var player: AudioPlayer

    var body: some View {
        label(.class("hidden w-36 shrink-0 items-center gap-2 text-slate-400 md:flex")) {
            span(.class("text-sm")) { player.volume == 0 ? "🔇" : "🔊" }
            input(
                .type(.range),
                .min(0),
                .max(100),
                .step(1),
                .value(String(player.volume)),
                .class("h-1.5 w-full cursor-pointer accent-indigo-600")
            )
            .onInput { event in
                if let text = event.targetValue, let value = Int(text) {
                    player.setVolume(value)
                }
            }
        }
    }
}
