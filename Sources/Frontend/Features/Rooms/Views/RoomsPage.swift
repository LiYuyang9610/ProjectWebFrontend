import ElementaryUI

/// Shared rooms page. Under construction: for now it only checks the connection to the backend.
@View
struct RoomsPage {
    var store: RoomStore

    var body: some View {
        div {
            PageHero(
                eyebrow: "Module · Rooms",
                title: "Shared Rooms",
                subtitle: "Listen to the same station together with friends. Work in progress — for now this page only checks the connection to the room service."
            )

            div(.class("mx-auto max-w-6xl space-y-6 px-4 py-8 sm:px-6")) {
                for check in RoomStore.DiagnosticCheck.allCases {
                    CheckPanel(store: store, check: check)
                }
            }
        }
    }
}

/// Sends one diagnostic request (e.g. `GET /api/room/ping`) and shows the response.
@View
struct CheckPanel {
    var store: RoomStore
    var check: RoomStore.DiagnosticCheck

    var body: some View {
        section(.class("space-y-4 rounded-2xl border border-zinc-200 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-ink-850")) {
            div(.class("flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between")) {
                div(.class("space-y-1")) {
                    h2(.class("text-base font-semibold text-zinc-900 dark:text-white")) { check.title }
                    p(.class("text-sm text-zinc-500 dark:text-zinc-400")) {
                        "Sends "
                        code(.class("rounded bg-zinc-100 px-1.5 py-0.5 font-mono text-xs text-zinc-700 dark:bg-white/5 dark:text-zinc-300")) { check.requestLine }
                        " and shows the response."
                    }
                }
                button(
                    .type(.button),
                    .class("inline-flex shrink-0 items-center justify-center gap-2 rounded-lg bg-gradient-to-br from-brand-500 to-fuchsia-500 px-5 py-2 text-sm font-semibold text-white shadow-lg shadow-brand-500/30 transition hover:brightness-110 disabled:cursor-not-allowed disabled:opacity-60")
                ) {
                    if store.isRunning(check) {
                        Spinner()
                        "Running…"
                    } else {
                        check.buttonLabel
                    }
                }
                .attributes(.disabled, when: store.isRunning(check))
                .onClick { store.run(check) }
            }

            CheckResultView(state: store.state(of: check))
        }
    }
}

@View
struct CheckResultView {
    var state: RoomStore.CheckState

    var body: some View {
        switch state {
        case .idle:
            p(.class("text-sm text-zinc-400 dark:text-zinc-500")) { "No request sent yet." }
        case .loading:
            p(.class("text-sm text-zinc-500 dark:text-zinc-400")) { "Waiting for the response…" }
        case .responded(let result):
            div(.class("space-y-2")) {
                div(.class("flex items-center gap-2 text-sm")) {
                    if result.isSuccess {
                        span(.class("rounded-md bg-emerald-100 px-2 py-0.5 font-mono text-xs font-semibold text-emerald-700 dark:bg-emerald-500/15 dark:text-emerald-300")) {
                            StatusLabel(status: result.status, statusText: result.statusText)
                        }
                    } else {
                        span(.class("rounded-md bg-rose-100 px-2 py-0.5 font-mono text-xs font-semibold text-rose-700 dark:bg-rose-500/15 dark:text-rose-300")) {
                            StatusLabel(status: result.status, statusText: result.statusText)
                        }
                    }
                    span(.class("text-xs text-zinc-500 dark:text-zinc-400")) { "\(result.durationMs) ms" }
                }
                if result.body.isEmpty {
                    p(.class("text-sm italic text-zinc-400 dark:text-zinc-500")) { "(empty body)" }
                } else {
                    pre(.class("max-h-80 overflow-auto whitespace-pre-wrap break-all rounded-lg bg-zinc-50 p-3 font-mono text-xs text-zinc-800 ring-1 ring-zinc-200 dark:bg-ink-900 dark:text-zinc-200 dark:ring-white/10")) {
                        result.body
                    }
                }
            }
        case .failed(let message, let durationMs):
            div(.class("rounded-lg border border-rose-200 bg-rose-50 p-3 text-sm text-rose-700 dark:border-rose-500/30 dark:bg-rose-500/10 dark:text-rose-300")) {
                "No response: \(message) · \(durationMs) ms"
            }
        }
    }
}

/// e.g. "200 OK"; HTTP/2 responses have an empty status text, so only the code is shown then.
@View
struct StatusLabel {
    var status: Int
    var statusText: String

    var body: some View {
        if statusText.isEmpty {
            "\(status)"
        } else {
            "\(status) \(statusText)"
        }
    }
}
