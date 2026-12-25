import ElementaryUI

/// Shared rooms page: invite code & permissions, the current room, and the live room list.
/// Everything needs a signed-in user; signed-out visitors get a log-in prompt.
@View
struct RoomsPage {
    var store: RoomStore
    var account: AccountStore

    var body: some View {
        div {
            PageHero(
                eyebrow: "Module · Rooms",
                title: "Shared Rooms",
                subtitle: "Listen to the same station together with friends."
            )

            div(.class("mx-auto max-w-6xl space-y-6 px-4 py-8 sm:px-6")) {
                switch account.session {
                case .checking:
                    SkeletonList(rows: 3)
                case .signedOut:
                    SignInPrompt(account: account)
                case .signedIn(let user):
                    RoomsLobby(store: store, user: user)
                }
            }
        }
    }
}

@View
struct SignInPrompt {
    var account: AccountStore

    var body: some View {
        div(.class("flex flex-col items-center justify-center rounded-2xl border border-dashed border-zinc-300 bg-zinc-50 px-6 py-16 text-center dark:border-white/10 dark:bg-ink-850")) {
            span(.class("text-4xl")) { "🎧" }
            p(.class("mt-4 text-base font-semibold text-zinc-800 dark:text-zinc-100")) { "Log in to see the rooms" }
            p(.class("mt-1 max-w-md text-sm text-zinc-500 dark:text-zinc-400")) {
                "Join a friend's room to hear what they are playing, or redeem an invite code to open your own."
            }
            button(
                .type(.button),
                .class("mt-5 inline-flex items-center rounded-lg bg-gradient-to-br from-brand-500 to-fuchsia-500 px-5 py-2 text-sm font-semibold text-white shadow-lg shadow-brand-500/30 transition hover:brightness-110")
            ) { "Log in" }
                .onClick { account.openDialog(.login) }
        }
    }
}

/// Signed-in content. Appearing (entering the tab, or logging in on it) loads permissions and rooms.
@View
struct RoomsLobby {
    var store: RoomStore
    var user: UserProfile

    var body: some View {
        div(.class("space-y-6")) {
            InvitePanel(store: store)

            if let session = store.session {
                CurrentRoomPanel(store: store, session: session)
            }

            if let notice = store.sessionNotice {
                div(.class("flex items-start justify-between gap-3 rounded-xl border border-amber-200 bg-amber-50 p-4 text-sm text-amber-800 dark:border-amber-400/30 dark:bg-amber-400/10 dark:text-amber-200")) {
                    p { notice }
                    button(.type(.button), .title("Dismiss"), .class("shrink-0 text-base leading-none opacity-60 transition hover:opacity-100")) { "×" }
                        .onClick { store.dismissSessionNotice() }
                }
            }

            RoomListPanel(store: store, user: user)
        }
        .task {
            await store.pageAppeared()
        }
    }
}

/// Live rooms, with refresh and (for users allowed to share) "Open a room".
@View
struct RoomListPanel {
    var store: RoomStore
    var user: UserProfile

    var body: some View {
        section(.class("space-y-4 rounded-2xl border border-zinc-200 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-ink-850")) {
            div(.class("flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between")) {
                div(.class("space-y-1")) {
                    h2(.class("text-base font-semibold text-zinc-900 dark:text-white")) { "Live rooms" }
                    p(.class("text-sm text-zinc-500 dark:text-zinc-400")) {
                        if store.hasLoadedRooms {
                            store.rooms.count == 1 ? "1 room is live." : "\(store.rooms.count) rooms are live."
                        } else {
                            "Rooms that are live right now."
                        }
                    }
                }

                div(.class("flex shrink-0 gap-2")) {
                    button(
                        .type(.button),
                        .class("inline-flex items-center justify-center gap-2 rounded-lg border border-zinc-200 bg-white px-4 py-2 text-sm font-semibold text-zinc-700 shadow-sm transition hover:border-brand-300 hover:text-brand-700 disabled:cursor-not-allowed disabled:opacity-60 dark:border-white/10 dark:bg-ink-800 dark:text-zinc-200 dark:hover:border-brand-400/50 dark:hover:text-brand-300")
                    ) {
                        if store.isLoadingRooms {
                            Spinner()
                        }
                        "Refresh"
                    }
                    .attributes(.disabled, when: store.isLoadingRooms)
                    .onClick { store.refreshRooms() }

                    if store.permissions.supportSharing {
                        button(
                            .type(.button),
                            .class("inline-flex items-center justify-center rounded-lg bg-gradient-to-br from-brand-500 to-fuchsia-500 px-4 py-2 text-sm font-semibold text-white shadow-lg shadow-brand-500/30 transition hover:brightness-110 disabled:cursor-not-allowed disabled:opacity-50 disabled:shadow-none")
                        ) { "Open a room" }
                            .attributes(.disabled, when: store.openRoomBlocker != nil)
                            .onClick { store.openRoom() }
                    }
                }
            }

            if store.permissions.supportSharing, let blocker = store.openRoomBlocker {
                p(.class("text-xs text-zinc-500 dark:text-zinc-400")) { blocker }
            }

            if let error = store.roomsError {
                ErrorBanner(message: error) { store.refreshRooms() }
            } else if !store.hasLoadedRooms {
                SkeletonList(rows: 3)
            } else if store.rooms.isEmpty {
                EmptyState(icon: "🎧", title: "No live rooms right now", message: "Check back later, or press Refresh.")
            } else {
                div(.class("grid gap-3 sm:grid-cols-2 lg:grid-cols-3")) {
                    ForEach(store.rooms) { room in
                        RoomCard(store: store, room: room, isOwn: room.hostUserId == user.id)
                    }
                }
            }
        }
    }
}

@View
struct RoomCard {
    var store: RoomStore
    var room: RoomSummary
    /// Hosted by the signed-in user
    var isOwn: Bool

    var body: some View {
        div(.class("flex items-center gap-3 rounded-xl border border-zinc-200 bg-white p-3 dark:border-white/10 dark:bg-ink-800")) {
            span(.class("flex size-11 shrink-0 items-center justify-center rounded-lg bg-brand-100 text-xl dark:bg-brand-500/15")) { "🎧" }
            div(.class("min-w-0 flex-1")) {
                p(.class("truncate text-sm font-semibold text-zinc-900 dark:text-white")) { "Host #\(room.hostUserId)" }
                p(.class("truncate text-xs text-zinc-500 dark:text-zinc-400")) {
                    "Room \(room.roomId) · \(room.peerCount) \(room.peerCount == 1 ? "person" : "people")"
                }
            }
            if isOwn || (store.session?.isHost == true && store.session?.roomId == room.roomId) {
                span(.class("shrink-0 rounded-md bg-zinc-100 px-2 py-1 text-xs font-medium text-zinc-500 dark:bg-white/5 dark:text-zinc-400")) { "Your room" }
            } else if store.session?.roomId == room.roomId {
                span(.class("shrink-0 rounded-md bg-emerald-100 px-2 py-1 text-xs font-medium text-emerald-700 dark:bg-emerald-500/15 dark:text-emerald-300")) { "Joined" }
            } else {
                button(
                    .type(.button),
                    .class("shrink-0 rounded-lg bg-brand-600 px-3 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-brand-500 disabled:cursor-not-allowed disabled:opacity-50 dark:bg-brand-500 dark:hover:bg-brand-400")
                ) { "Join" }
                    .attributes(.disabled, when: store.session != nil)
                    .onClick { store.join(room) }
            }
        }
    }
}
