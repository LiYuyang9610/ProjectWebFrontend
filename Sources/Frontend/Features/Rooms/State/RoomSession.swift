import JavaScriptKit
import Reactivity

/// One live room, as host or as listener: the signaling socket plus the WebRTC connections.
///
/// 1-to-N star: the host keeps one `PeerConnection` per listener and sends them the shared audio;
/// a listener keeps a single connection to the host. Signaling messages are handled one at a time,
/// in arrival order.
///
/// Lives in `RoomStore`, not in a view, so the room keeps running while other tabs are shown.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class RoomSession: @unchecked Sendable {
    enum Role: Equatable, Sendable {
        case host
        case listener(roomId: String, hostUserId: String)
    }

    enum Phase: Equatable, Sendable {
        /// Fetching ICE servers, connecting the socket, waiting for ROOM_CREATED / ROOM_JOINED
        case connecting
        case active(roomId: String)
        /// Over; `RoomStore` drops the session right away
        case ended
    }

    let role: Role
    private(set) var phase: Phase = .connecting
    /// Host: each listener's WebRTC connection state, by user id
    private(set) var listenerStates: [String: String] = [:]
    /// Listener: WebRTC connection state with the host
    private(set) var mediaState = "new"
    /// Listener: the browser refused to start playback without a click
    private(set) var needsTapToPlay = false
    /// Last non-fatal error from the server
    private(set) var notice: String?

    /// Called once when the room is created / joined.
    @ReactiveIgnored var onActive: (() -> Void)? = nil
    /// Called once when the session ends, with the reason to show (nil when the user left).
    @ReactiveIgnored var onEnded: ((String?) -> Void)? = nil

    @ReactiveIgnored private var socket: WebSocketConnection? = nil
    @ReactiveIgnored private var peers: [String: PeerConnection] = [:]
    @ReactiveIgnored private var iceServersJSON = ""
    /// Host: the audio sent to every listener
    @ReactiveIgnored private var outgoingStream: JSObject? = nil
    /// Listener: plays the host's audio
    @ReactiveIgnored private var remoteAudio: JSObject? = nil

    private let api = SharingAPI()
    private let task = LatestTask()
    private static let keepAliveInterval: Duration = .seconds(30)

    private init(role: Role) {
        self.role = role
    }

    /// Opens a room that shares `audio` (a `MediaStream`).
    static func host(sharing audio: JSObject) -> RoomSession {
        let session = RoomSession(role: .host)
        session.outgoingStream = audio
        return session
    }

    /// Joins `room`. Call from the click handler: the audio element is created and primed there,
    /// because Safari only lets an element play once it was started inside a user gesture.
    static func listener(joining room: RoomSummary) -> RoomSession {
        let session = RoomSession(role: .listener(roomId: room.roomId, hostUserId: room.hostUserId))
        if let audio = JSObject.global.Audio.function?.new() {
            audio["autoplay"] = .boolean(true)
            // Rejects (no source yet); called only to unlock the element, so the rejection is ignored
            if let object = audio.play!().object, let promise = JSPromise(object) {
                let pending = UncheckedSendable(promise)
                Task { _ = try? await pending.value.value() }
            }
            session.remoteAudio = audio
        }
        return session
    }

    var isHost: Bool { role == .host }

    var roomId: String? {
        switch (phase, role) {
        case (.active(let roomId), _): return roomId
        case (_, .listener(let roomId, _)): return roomId
        default: return nil
        }
    }

    var connectedListenerCount: Int {
        listenerStates.values.filter { $0 == "connected" }.count
    }

    func start() {
        task.run { await self.run() }
    }

    /// Leaves the room (the host's leaving dismisses it for everyone).
    func leave() {
        guard phase != .ended else { return }
        socket?.send(SignalingCommand.leaveRoom.json)
        end(reason: nil)
    }

    /// Retries playback from a click, after the browser blocked it.
    func resumeAudio() {
        guard let audio = remoteAudio else { return }
        needsTapToPlay = false
        play(audio)
    }

    // MARK: - Session loop

    private func run() async {
        do {
            iceServersJSON = try await api.iceServersJSON()
        } catch is CancellationError {
            return
        } catch {
            end(reason: "Could not load the ICE servers. \(SharingError.message(for: error))")
            return
        }

        guard let socket = WebSocketConnection(url: SharingAPI.signalingURL) else {
            end(reason: "This browser cannot open a WebSocket.")
            return
        }
        self.socket = socket

        await withDiscardingTaskGroup { group in
            group.addTask { await self.keepAlive() }
            for await event in socket.events {
                guard phase != .ended else { break }
                await handle(event)
            }
            group.cancelAll()
        }
        // The socket went away without a close event (normally `.closed` has ended the session already)
        if phase != .ended && !Task.isCancelled {
            end(reason: "Connection to the room server was lost.")
        }
    }

    private func keepAlive() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: Self.keepAliveInterval)
            guard !Task.isCancelled else { return }
            socket?.send(SignalingCommand.ping.json)
        }
    }

    private func handle(_ event: WebSocketConnection.Event) async {
        switch event {
        case .opened:
            switch role {
            case .host:
                socket?.send(SignalingCommand.createRoom(enableVideo: false).json)
            case .listener(let roomId, _):
                socket?.send(SignalingCommand.joinRoom(roomId: roomId).json)
            }
        case .message(let text):
            if let message = SignalingMessage(json: text) {
                await handle(message)
            }
        case .error:
            break  // `.closed` follows
        case .closed(let code, let reason, _):
            end(reason: Self.closeMessage(code: code, reason: reason, wasConnected: phase != .connecting))
        }
    }

    private func handle(_ message: SignalingMessage) async {
        switch message.kind {
        case .roomCreated:
            if let roomId = message.roomId {
                activate(roomId: roomId)
            }
        case .roomJoined:
            guard case .listener(let roomId, let knownHost) = role else { return }
            let host = message.fromUserId ?? knownHost
            _ = peer(for: host)
            activate(roomId: message.roomId ?? roomId)
        case .peerJoined:
            if let listener = message.fromUserId {
                await sendOffer(to: listener)
            }
        case .peerLeft:
            if let listener = message.fromUserId {
                closePeer(listener)
            }
        case .roomClosed:
            end(reason: "The host ended the room.")
        case .offer:
            if let host = message.fromUserId, let offer = message.payload {
                await answer(host: host, offer: offer)
            }
        case .answer:
            if let listener = message.fromUserId, let answer = message.payload {
                do {
                    try await peers[listener]?.setRemoteDescription(answer)
                } catch {
                    notice = "Could not connect to a listener (\(Self.describe(error)))."
                }
            }
        case .iceCandidate:
            if let from = message.fromUserId, let candidate = message.payload {
                await peers[from]?.addIceCandidate(candidate)
            }
        case .pong:
            break
        case .error:
            let text = message.error ?? "Unknown error"
            if phase == .connecting {
                // Could not create / join the room
                socket?.send(SignalingCommand.leaveRoom.json)
                end(reason: text)
            } else {
                notice = text
            }
        }
    }

    private func activate(roomId: String) {
        guard phase == .connecting else { return }
        phase = .active(roomId: roomId)
        let callback = self.onActive
        self.onActive = nil
        callback?()
    }

    // MARK: - WebRTC

    /// The connection to `userId`, created on first use.
    private func peer(for userId: String) -> PeerConnection? {
        if let existing = peers[userId] {
            return existing
        }
        let peer: PeerConnection
        do {
            peer = try PeerConnection(iceServersJSON: iceServersJSON)
        } catch {
            notice = "This browser does not support WebRTC."
            return nil
        }
        peer.onIceCandidate = { [weak self] candidate in
            self?.socket?.send(SignalingCommand.iceCandidate(to: userId, payload: candidate).json)
        }
        peer.onStateChange = { [weak self] state in
            guard let self else { return }
            if self.isHost {
                if self.listenerStates[userId] != nil {
                    self.listenerStates[userId] = state
                }
            } else {
                self.mediaState = state
            }
        }
        if isHost {
            listenerStates[userId] = "new"
        } else {
            peer.onRemoteStream = { [weak self] stream in
                guard let self, let audio = self.remoteAudio else { return }
                audio["srcObject"] = .object(stream)
                self.play(audio)
            }
        }
        peers[userId] = peer
        return peer
    }

    /// Host: a listener joined; send them the shared audio.
    private func sendOffer(to listener: String) async {
        closePeer(listener)  // A rejoin replaces the old connection
        guard let peer = peer(for: listener) else { return }
        if let outgoingStream {
            peer.addTracks(from: outgoingStream)
        }
        do {
            let offer = try await peer.makeOffer()
            socket?.send(SignalingCommand.offer(to: listener, payload: offer).json)
        } catch {
            notice = "Could not connect to a listener (\(Self.describe(error)))."
            closePeer(listener)
        }
    }

    /// Listener: the host's offer arrived.
    private func answer(host: String, offer: String) async {
        guard let peer = peer(for: host) else { return }
        do {
            try await peer.setRemoteDescription(offer)
            let answer = try await peer.makeAnswer()
            socket?.send(SignalingCommand.answer(to: host, payload: answer).json)
        } catch {
            notice = "Could not connect to the host (\(Self.describe(error)))."
        }
    }

    private func closePeer(_ userId: String) {
        peers.removeValue(forKey: userId)?.close()
        listenerStates.removeValue(forKey: userId)
    }

    private func play(_ audio: JSObject) {
        guard let object = audio.play!().object, let promise = JSPromise(object) else { return }
        // JS objects are not Sendable; everything runs on the single JS thread anyway
        let pending = UncheckedSendable(promise)
        Task {
            do {
                _ = try await pending.value.value()
            } catch {
                // Typed throws are not inferred inside a `Task` closure, so `error` is `any Error` here
                if (error as? JSException)?.errorName == "NotAllowedError", self.phase != .ended {
                    self.needsTapToPlay = true
                }
            }
        }
    }

    // MARK: - Teardown

    private func end(reason: String?) {
        guard phase != .ended else { return }
        phase = .ended
        for peer in peers.values {
            peer.close()
        }
        peers = [:]
        listenerStates = [:]
        if let audio = remoteAudio {
            _ = audio.pause!()
            audio["srcObject"] = .null
        }
        remoteAudio = nil
        socket?.close(code: 1000, reason: "Left the room")
        socket = nil
        task.cancel()
        onActive = nil
        let callback = self.onEnded
        self.onEnded = nil
        callback?(reason)
    }

    private static func closeMessage(code: Int, reason: String, wasConnected: Bool) -> String {
        if !reason.isEmpty {
            return "Disconnected: \(reason) (code \(code))."
        }
        if code == 1006 && !wasConnected {
            // The handshake failed: the server refused it (e.g. not signed in) or is unreachable
            return "Could not connect to the room server. Try logging in again."
        }
        return "Connection to the room server was lost (code \(code))."
    }

    private static func describe(_ error: any Error) -> String {
        switch error {
        case WebRTCError.unsupported: return "WebRTC is not supported"
        case WebRTCError.invalidDescription: return "invalid session description"
        case WebRTCError.failed(let message): return message
        default: return "unknown error"
        }
    }
}
