import ElementaryUI

/// The room the user is in: hosting (with Dismiss) or listening (with Leave).
@View
struct CurrentRoomPanel {
    var store: RoomStore
    var session: RoomSession

    var body: some View {
        section(.class("space-y-4 rounded-2xl border border-brand-200 bg-brand-50/60 p-5 shadow-sm dark:border-brand-400/30 dark:bg-brand-500/10")) {
            div(.class("flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between")) {
                div(.class("flex min-w-0 items-center gap-3")) {
                    span(.class("flex size-11 shrink-0 items-center justify-center rounded-full bg-gradient-to-br from-brand-500 to-fuchsia-500 text-xl text-white shadow-md shadow-brand-500/30")) {
                        session.isHost ? "📡" : "🎧"
                    }
                    div(.class("min-w-0 space-y-0.5")) {
                        h2(.class("truncate text-base font-semibold text-zinc-900 dark:text-white")) { heading }
                        p(.class("truncate text-sm text-zinc-600 dark:text-zinc-300")) { detail }
                    }
                }

                div(.class("flex shrink-0 items-center gap-2")) {
                    if session.needsTapToPlay {
                        button(
                            .type(.button),
                            .class("inline-flex items-center rounded-lg bg-gradient-to-br from-brand-500 to-fuchsia-500 px-4 py-2 text-sm font-semibold text-white shadow-lg shadow-brand-500/30 transition hover:brightness-110")
                        ) { "▶ Play audio" }
                            .onClick { session.resumeAudio() }
                    }
                    button(
                        .type(.button),
                        .class("inline-flex items-center justify-center rounded-lg border border-zinc-200 bg-white px-4 py-2 text-sm font-semibold text-zinc-700 shadow-sm transition hover:border-rose-300 hover:text-rose-600 dark:border-white/10 dark:bg-ink-800 dark:text-zinc-200 dark:hover:border-rose-400/50 dark:hover:text-rose-300")
                    ) { session.isHost ? "Dismiss" : "Leave" }
                        .onClick { store.leave() }
                }
            }

            if session.isHost, session.phase != .connecting, !store.canShareAudio {
                p(.class("rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-sm text-amber-800 dark:border-amber-400/30 dark:bg-amber-400/10 dark:text-amber-200")) {
                    "Listeners hear silence right now: play a station that shows the live spectrum on the Radio tab."
                }
            }

            if let notice = session.notice {
                p(.class("text-sm text-rose-600 dark:text-rose-400")) { notice }
            }
        }
    }

    private var heading: String {
        switch (session.phase, session.role) {
        case (.connecting, .host):
            return "Opening your room…"
        case (.connecting, .listener(let roomId, _)):
            return "Joining room \(roomId)…"
        case (_, .host):
            return "You are hosting room \(session.roomId ?? "")"
        case (_, .listener(_, let hostUserId)):
            return "Listening to Host #\(hostUserId)"
        }
    }

    private var detail: String {
        if session.phase == .connecting {
            return "Connecting to the room server…"
        }
        if session.isHost {
            let total = session.listenerStates.count
            let listeners = total == 1 ? "1 listener" : "\(total) listeners"
            return "Sharing the radio's audio · \(listeners), \(session.connectedListenerCount) connected"
        }
        let room = "Room \(session.roomId ?? "")"
        switch session.mediaState {
        case "connected": return "\(room) · ● Live"
        case "failed": return "\(room) · Could not connect to the host's audio"
        case "disconnected": return "\(room) · Reconnecting…"
        default: return "\(room) · Connecting audio…"
        }
    }
}
