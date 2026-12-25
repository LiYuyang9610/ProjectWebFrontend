import ElementaryUI

/// Sharing permissions, unexpired invite codes, and a field to redeem a new code.
@View
struct InvitePanel {
    var store: RoomStore

    var body: some View {
        section(.class("space-y-4 rounded-2xl border border-zinc-200 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-ink-850")) {
            div(.class("space-y-1")) {
                h2(.class("text-base font-semibold text-zinc-900 dark:text-white")) { "Invite code & permissions" }
                p(.class("text-sm text-zinc-500 dark:text-zinc-400")) {
                    "Anyone signed in can join rooms. Opening a room needs an invite code; each code lasts 24 hours from when it is redeemed."
                }
            }

            switch store.invites {
            case .loading:
                div(.class("flex flex-wrap gap-2")) {
                    for _ in 0..<3 {
                        span(.class("h-7 w-28 animate-pulse rounded-full bg-zinc-200 dark:bg-ink-700")) {}
                    }
                }
            case .failed(let message):
                ErrorBanner(message: message) { store.retryInvites() }
            case .loaded(let status):
                div(.class("flex flex-wrap gap-2")) {
                    PermissionBadge(name: "Open rooms", isGranted: status.permissions.supportSharing)
                    PermissionBadge(name: "TURN relay", isGranted: status.permissions.supportTurn)
                    PermissionBadge(name: "Video", isGranted: status.permissions.supportVideo)
                }
                if !status.activeCodes.isEmpty {
                    ul(.class("divide-y divide-zinc-100 rounded-lg border border-zinc-200 dark:divide-white/5 dark:border-white/10")) {
                        ForEach(status.activeCodes) { invite in
                            InviteCodeRow(invite: invite)
                        }
                    }
                }
            }

            div(.class("flex flex-col gap-2 sm:flex-row")) {
                input(
                    .type(.text),
                    .placeholder("Invite code, e.g. ABC12345"),
                    .maxlength(64),
                    .custom(name: "autocomplete", value: "off"),
                    .custom(name: "autocapitalize", value: "characters"),
                    .custom(name: "spellcheck", value: "false"),
                    .class("w-full rounded-lg border border-zinc-300 bg-white px-3 py-2 font-mono text-sm uppercase text-zinc-900 placeholder:font-sans placeholder:normal-case placeholder:text-zinc-400 focus:border-brand-500 focus:ring-4 focus:ring-brand-500/15 focus:outline-none sm:max-w-xs dark:border-white/10 dark:bg-ink-900 dark:text-zinc-100 dark:placeholder:text-zinc-500 dark:focus:border-brand-400 dark:focus:ring-brand-400/20")
                )
                .bindValue(#Binding(store.inviteCode))
                .onKeyDown { event in
                    if event.key == "Enter" {
                        store.redeem()
                    }
                }

                button(
                    .type(.button),
                    .class("inline-flex shrink-0 items-center justify-center gap-2 rounded-lg bg-gradient-to-br from-brand-500 to-fuchsia-500 px-5 py-2 text-sm font-semibold text-white shadow-lg shadow-brand-500/30 transition hover:brightness-110 disabled:cursor-not-allowed disabled:opacity-60")
                ) {
                    if store.isRedeeming {
                        Spinner()
                    }
                    "Redeem"
                }
                .attributes(.disabled, when: store.isRedeeming)
                .onClick { store.redeem() }
            }

            if let feedback = store.redeemFeedback {
                if feedback.isSuccess {
                    p(.class("text-sm text-emerald-600 dark:text-emerald-400")) { "✓ \(feedback.message)" }
                } else {
                    p(.class("text-sm text-rose-600 dark:text-rose-400")) { feedback.message }
                }
            }
        }
    }
}

@View
struct PermissionBadge {
    var name: String
    var isGranted: Bool

    var body: some View {
        if isGranted {
            span(.class("inline-flex items-center gap-1.5 rounded-full bg-emerald-100 px-3 py-1 text-xs font-semibold text-emerald-700 dark:bg-emerald-500/15 dark:text-emerald-300")) {
                "✓ \(name)"
            }
        } else {
            span(.class("inline-flex items-center gap-1.5 rounded-full bg-zinc-100 px-3 py-1 text-xs font-medium text-zinc-400 line-through dark:bg-white/5 dark:text-zinc-500")) {
                "✗ \(name)"
            }
        }
    }
}

@View
struct InviteCodeRow {
    var invite: InviteCode

    var body: some View {
        li(.class("flex flex-wrap items-center justify-between gap-2 px-3 py-2 text-sm")) {
            div(.class("flex flex-wrap items-center gap-2")) {
                span(.class("font-mono font-semibold text-zinc-800 dark:text-zinc-100")) { invite.code }
                span(.class("text-xs text-zinc-500 dark:text-zinc-400")) { grants }
            }
            span(.class("text-xs text-zinc-500 dark:text-zinc-400")) { "Expires \(Browser.localDateTime(invite.expiresAt))" }
        }
    }

    /// e.g. "Rooms · TURN"
    private var grants: String {
        var parts: [String] = []
        if invite.supportSharing { parts.append("Rooms") }
        if invite.supportTurn { parts.append("TURN") }
        if invite.supportVideo { parts.append("Video") }
        return parts.isEmpty ? "No permissions" : parts.joined(separator: " · ")
    }
}
