import Reactivity

/// State of the shared-room module: invite codes and permissions, the live room list,
/// and the room the user is in (`session`).
///
/// Every request needs a signed-in user (the backend reads the session cookie), so the page only
/// drives this store while signed in, and `signedOut()` resets it.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class RoomStore: @unchecked Sendable {
    enum InviteState: Equatable, Sendable {
        case loading
        case loaded(InviteStatus)
        case failed(String)
    }

    struct RedeemFeedback: Equatable, Sendable {
        let isSuccess: Bool
        let message: String
    }

    // MARK: - Invites

    private(set) var invites: InviteState = .loading
    /// Bound to the invite code field
    var inviteCode = ""
    private(set) var isRedeeming = false
    private(set) var redeemFeedback: RedeemFeedback?

    // MARK: - Rooms

    private(set) var rooms: [RoomSummary] = []
    private(set) var isLoadingRooms = false
    private(set) var hasLoadedRooms = false
    private(set) var roomsError: String?

    // MARK: - Current room

    /// The room the user is hosting or listening to; survives tab switches.
    private(set) var session: RoomSession?
    /// Why the last room ended (host left, connection lost…); cleared when another one starts.
    private(set) var sessionNotice: String?

    /// The radio player, whose audio the host shares
    private let radio: RadioStore
    private let api = SharingAPI()
    private let invitesTask = LatestTask()
    private let redeemTask = LatestTask()
    private let roomsTask = LatestTask()

    init(radio: RadioStore) {
        self.radio = radio
    }

    var permissions: SharingPermissions {
        if case .loaded(let status) = invites { return status.permissions }
        return .none
    }

    // MARK: - Page

    /// Loads permissions and rooms each time the signed-in rooms page appears
    /// (inside the view's `.task`, cancelled when the page disappears).
    func pageAppeared() async {
        async let invitesLoaded: Void = loadInvites()
        async let roomsLoaded: Void = loadRooms()
        _ = await (invitesLoaded, roomsLoaded)
    }

    /// The user signed out: leave any room and forget everything tied to the account.
    func signedOut() {
        session?.leave()
        invitesTask.cancel()
        redeemTask.cancel()
        roomsTask.cancel()
        invites = .loading
        inviteCode = ""
        isRedeeming = false
        redeemFeedback = nil
        rooms = []
        isLoadingRooms = false
        hasLoadedRooms = false
        roomsError = nil
        sessionNotice = nil
    }

    // MARK: - Invites

    func retryInvites() {
        invitesTask.run { await self.loadInvites() }
    }

    private func loadInvites() async {
        if case .loaded = invites {
            // Keep showing the known permissions while refreshing
        } else {
            invites = .loading
        }
        do {
            invites = .loaded(try await api.inviteStatus())
        } catch is CancellationError {
            return
        } catch {
            if case .loaded = invites { return }  // Keep the last known state
            invites = .failed(SharingError.message(for: error))
        }
    }

    func redeem() {
        let code = inviteCode.trimmed
        guard !isRedeeming else { return }
        guard !code.isEmpty else {
            redeemFeedback = RedeemFeedback(isSuccess: false, message: SharingError.emptyCode.message)
            return
        }
        isRedeeming = true
        redeemFeedback = nil
        redeemTask.run { await self.performRedeem(code: code) }
    }

    private func performRedeem(code: String) async {
        do {
            let result = try await api.redeem(code: code)
            var codes: [InviteCode] = []
            if case .loaded(let status) = invites {
                codes = status.activeCodes.filter { $0.code != result.redeemedCode.code }
            }
            codes.append(result.redeemedCode)
            invites = .loaded(InviteStatus(permissions: result.permissions, activeCodes: codes))
            inviteCode = ""
            redeemFeedback = RedeemFeedback(
                isSuccess: true,
                message: "Code \(result.redeemedCode.code) redeemed. It is valid until \(Browser.localDateTime(result.redeemedCode.expiresAt))."
            )
        } catch is CancellationError {
            return
        } catch {
            redeemFeedback = RedeemFeedback(isSuccess: false, message: SharingError.message(for: error))
        }
        isRedeeming = false
    }

    // MARK: - Rooms

    func refreshRooms() {
        roomsTask.run { await self.loadRooms() }
    }

    private func loadRooms() async {
        isLoadingRooms = true
        roomsError = nil
        do {
            rooms = try await api.rooms()
            hasLoadedRooms = true
            isLoadingRooms = false
        } catch is CancellationError {
            isLoadingRooms = false
        } catch {
            roomsError = SharingError.message(for: error)
            isLoadingRooms = false
        }
    }

    // MARK: - Hosting

    /// Whether the radio currently plays audio that a room can share.
    var canShareAudio: Bool {
        radio.player.canShareAudio
    }

    /// Why the user cannot open a room right now; nil when they can.
    /// Only meaningful with `supportSharing` (the button is hidden otherwise).
    var openRoomBlocker: String? {
        if session != nil {
            return "Leave your current room first."
        }
        if !canShareAudio {
            return "Play a station on the Radio tab first. Only stations that show the live spectrum can be shared."
        }
        return nil
    }

    func openRoom() {
        guard permissions.supportSharing, openRoomBlocker == nil,
            let audio = radio.player.shareableAudioStream()
        else { return }
        start(.host(sharing: audio))
    }

    // MARK: - Listening

    func join(_ room: RoomSummary) {
        guard session == nil else { return }
        // The shared audio replaces the local radio
        radio.stop()
        start(.listener(joining: room))
    }

    /// Leave as a listener, or dismiss the room as its host.
    func leave() {
        session?.leave()
    }

    private func start(_ session: RoomSession) {
        sessionNotice = nil
        // Refresh the list once the room exists, and again once it is gone
        session.onActive = { [weak self] in
            self?.refreshRooms()
        }
        session.onEnded = { [weak self, weak session] reason in
            guard let self, let session, self.session === session else { return }
            self.session = nil
            self.sessionNotice = reason
            self.refreshRooms()
        }
        self.session = session
        session.start()
    }

    func dismissSessionNotice() {
        sessionNotice = nil
    }
}
