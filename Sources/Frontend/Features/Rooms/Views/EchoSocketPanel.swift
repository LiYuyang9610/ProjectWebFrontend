import ElementaryUI

/// Dev-mode WebSocket echo test: connect / send button side by side with a manual disconnect, plus a message log.
@View
struct EchoSocketPanel {
    var tester: EchoSocketTester

    var body: some View {
        section(.class("space-y-4 rounded-2xl border border-zinc-200 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-ink-850")) {
            div(.class("flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between")) {
                div(.class("space-y-1")) {
                    div(.class("flex items-center gap-2")) {
                        h2(.class("text-base font-semibold text-zinc-900 dark:text-white")) { "WebSocket echo" }
                        SocketStatusBadge(status: tester.status)
                    }
                    p(.class("text-sm text-zinc-500 dark:text-zinc-400")) {
                        "Opens "
                        code(.class("rounded bg-zinc-100 px-1.5 py-0.5 font-mono text-xs text-zinc-700 dark:bg-white/5 dark:text-zinc-300")) { "WS \(RoomAPI.echoSocketPath)" }
                        " and sends test messages; the server echoes them back."
                    }
                }

                div(.class("flex shrink-0 gap-2")) {
                    button(
                        .type(.button),
                        .class("inline-flex items-center justify-center gap-2 rounded-lg bg-gradient-to-br from-brand-500 to-fuchsia-500 px-5 py-2 text-sm font-semibold text-white shadow-lg shadow-brand-500/30 transition hover:brightness-110 disabled:cursor-not-allowed disabled:opacity-60")
                    ) {
                        switch tester.status {
                        case .disconnected:
                            "Connect"
                        case .connecting:
                            Spinner()
                            "Connecting…"
                        case .connected:
                            "Send message"
                        case .closing:
                            Spinner()
                            "Closing…"
                        }
                    }
                    .attributes(.disabled, when: tester.status == .connecting || tester.status == .closing)
                    .onClick { tester.connectOrSend() }

                    button(
                        .type(.button),
                        .class("inline-flex items-center justify-center rounded-lg border border-zinc-200 bg-white px-4 py-2 text-sm font-semibold text-zinc-700 shadow-sm transition hover:border-rose-300 hover:text-rose-600 disabled:cursor-not-allowed disabled:opacity-50 disabled:hover:border-zinc-200 disabled:hover:text-zinc-700 dark:border-white/10 dark:bg-ink-800 dark:text-zinc-200 dark:hover:border-rose-400/50 dark:hover:text-rose-300 dark:disabled:hover:border-white/10 dark:disabled:hover:text-zinc-200")
                    ) { "Disconnect" }
                        .attributes(.disabled, when: !tester.canDisconnect)
                        .onClick { tester.disconnect() }
                }
            }

            SocketLogView(tester: tester)
        }
    }
}

@View
struct SocketStatusBadge {
    var status: EchoSocketTester.Status

    var body: some View {
        switch status {
        case .disconnected:
            span(.class("rounded-full bg-zinc-100 px-2 py-0.5 text-[11px] font-semibold text-zinc-500 dark:bg-white/5 dark:text-zinc-400")) { "Disconnected" }
        case .connecting:
            span(.class("rounded-full bg-amber-100 px-2 py-0.5 text-[11px] font-semibold text-amber-700 dark:bg-amber-500/15 dark:text-amber-300")) { "Connecting" }
        case .connected:
            span(.class("rounded-full bg-emerald-100 px-2 py-0.5 text-[11px] font-semibold text-emerald-700 dark:bg-emerald-500/15 dark:text-emerald-300")) { "● Connected" }
        case .closing:
            span(.class("rounded-full bg-amber-100 px-2 py-0.5 text-[11px] font-semibold text-amber-700 dark:bg-amber-500/15 dark:text-amber-300")) { "Closing" }
        }
    }
}

/// Message log, newest first.
@View
struct SocketLogView {
    var tester: EchoSocketTester

    var body: some View {
        if tester.log.isEmpty {
            p(.class("text-sm text-zinc-400 dark:text-zinc-500")) { "No messages yet." }
        } else {
            div(.class("space-y-2")) {
                div(.class("flex items-center justify-between text-xs text-zinc-500 dark:text-zinc-400")) {
                    span { "Log (newest first)" }
                    button(.type(.button), .class("font-medium text-brand-600 hover:underline dark:text-brand-300")) { "Clear" }
                        .onClick { tester.clearLog() }
                }
                ol(.class("max-h-80 space-y-1 overflow-auto rounded-lg bg-zinc-50 p-3 font-mono text-xs ring-1 ring-zinc-200 dark:bg-ink-900 dark:ring-white/10")) {
                    ForEach(Array(tester.log.reversed())) { entry in
                        SocketLogLine(entry: entry)
                    }
                }
            }
        }
    }
}

@View
struct SocketLogLine {
    var entry: EchoSocketTester.LogEntry

    var body: some View {
        li(.class("flex gap-2 break-all")) {
            span(.class("shrink-0 text-zinc-400 dark:text-zinc-500")) { entry.time }
            switch entry.kind {
            case .info:
                span(.class("shrink-0 text-zinc-500 dark:text-zinc-400")) { "•" }
                span(.class("text-zinc-600 dark:text-zinc-300")) { entry.text }
            case .sent:
                span(.class("shrink-0 font-bold text-brand-600 dark:text-brand-300")) { "→" }
                span(.class("text-zinc-800 dark:text-zinc-100")) { entry.text }
            case .received:
                span(.class("shrink-0 font-bold text-emerald-600 dark:text-emerald-400")) { "←" }
                span(.class("text-zinc-800 dark:text-zinc-100")) { entry.text }
            case .error:
                span(.class("shrink-0 font-bold text-rose-600 dark:text-rose-400")) { "!" }
                span(.class("text-rose-600 dark:text-rose-400")) { entry.text }
            }
        }
    }
}
