import JavaScriptKit

/// A message pushed by the signaling server (`/ws/sharing`).
///
/// Parsed with the browser's `JSON`, because `payload` (SDP / ICE candidate) is arbitrary JSON that
/// is only relayed: it is kept as JSON text and handed to `PeerConnection` unchanged.
struct SignalingMessage: Equatable, Sendable {
    enum Kind: String, Sendable {
        /// Host: the room exists (`roomId`)
        case roomCreated = "ROOM_CREATED"
        /// Listener: joined (`roomId`; `fromUserId` is the host)
        case roomJoined = "ROOM_JOINED"
        /// Host: a listener joined (`fromUserId`); send them an offer
        case peerJoined = "PEER_JOINED"
        /// Host: a listener left or dropped (`fromUserId`)
        case peerLeft = "PEER_LEFT"
        /// Listener: the host left; the room is gone
        case roomClosed = "ROOM_CLOSED"
        case offer = "OFFER"
        case answer = "ANSWER"
        case iceCandidate = "ICE_CANDIDATE"
        case pong = "PONG"
        /// Business or format error (`error`), e.g. no permission or no such room
        case error = "ERROR"
    }

    let kind: Kind
    let roomId: String?
    let fromUserId: String?
    let error: String?
    /// `payload` as JSON text
    let payload: String?

    /// Nil for invalid JSON or an unknown `type`.
    init?(json text: String) {
        guard let object = Browser.parseJSON(text)?.object,
            let type = object["type"].string,
            let kind = Kind(rawValue: type)
        else { return nil }
        self.kind = kind
        roomId = Self.text(object["roomId"])
        fromUserId = Self.text(object["fromUserId"])
        error = Self.text(object["error"]) ?? Self.text(object["message"])
        let payload = object["payload"]
        self.payload = payload.object != nil ? Browser.stringifyJSON(payload) : nil
    }

    /// Strings as is; numbers (e.g. a numeric user id) as integers.
    private static func text(_ value: JSValue) -> String? {
        if let string = value.string { return string }
        if let number = value.number { return String(Int(number)) }
        return nil
    }
}

/// A message sent to the signaling server.
enum SignalingCommand: Sendable {
    /// Host: open a room (needs `supportSharing`, and `supportVideo` for video)
    case createRoom(enableVideo: Bool)
    /// Listener: join a room (no invite code needed)
    case joinRoom(roomId: String)
    case leaveRoom
    /// Relayed to `targetUserId`; `payload` is JSON text
    case offer(to: String, payload: String)
    case answer(to: String, payload: String)
    case iceCandidate(to: String, payload: String)
    /// Keep-alive, answered with `PONG`
    case ping

    var json: String {
        guard let object = JSObject.global.Object.function?.new() else { return "{}" }
        func relay(_ type: String, _ target: String, _ payload: String) {
            object["type"] = .string(type)
            object["targetUserId"] = .string(target)
            object["payload"] = Browser.parseJSON(payload) ?? .null
        }
        switch self {
        case .createRoom(let enableVideo):
            object["type"] = "CREATE_ROOM"
            object["enableVideo"] = .boolean(enableVideo)
        case .joinRoom(let roomId):
            object["type"] = "JOIN_ROOM"
            object["roomId"] = .string(roomId)
        case .leaveRoom:
            object["type"] = "LEAVE_ROOM"
        case .offer(let target, let payload):
            relay("OFFER", target, payload)
        case .answer(let target, let payload):
            relay("ANSWER", target, payload)
        case .iceCandidate(let target, let payload):
            relay("ICE_CANDIDATE", target, payload)
        case .ping:
            object["type"] = "PING"
        }
        return Browser.stringifyJSON(.object(object)) ?? "{}"
    }
}
