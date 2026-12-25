/// Sharing permissions of the current user: the union (logical OR) of every unexpired invite code.
struct SharingPermissions: Decodable, Equatable, Sendable {
    /// May open a sharing room (audio)
    let supportSharing: Bool
    /// May relay through the TURN server (the backend then includes TURN credentials in the ICE servers)
    let supportTurn: Bool
    /// May share video when opening a room (not used by the frontend yet)
    let supportVideo: Bool

    static let none = SharingPermissions(supportSharing: false, supportTurn: false, supportVideo: false)
}

/// A redeemed invite code, valid for 24 hours from redemption.
struct InviteCode: Decodable, Equatable, Sendable, Identifiable {
    let code: String
    let supportSharing: Bool
    let supportTurn: Bool
    let supportVideo: Bool
    /// ISO-8601, UTC
    let redeemedAt: String
    /// ISO-8601, UTC
    let expiresAt: String

    var id: String { code }
}

/// `GET /api/sharing/invites/me`
struct InviteStatus: Decodable, Equatable, Sendable {
    let permissions: SharingPermissions
    let activeCodes: [InviteCode]

    init(permissions: SharingPermissions, activeCodes: [InviteCode]) {
        self.permissions = permissions
        self.activeCodes = activeCodes
    }

    private enum CodingKeys: String, CodingKey {
        case permissions
        case activeCodes
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        permissions = try container.decodeIfPresent(SharingPermissions.self, forKey: .permissions) ?? .none
        activeCodes = try container.decodeIfPresent([InviteCode].self, forKey: .activeCodes) ?? []
    }
}

/// `POST /api/sharing/invites/redeem`
struct RedeemResult: Decodable, Sendable {
    let redeemedCode: InviteCode
    /// Merged permissions after the redemption
    let permissions: SharingPermissions
}

/// One entry of `GET /api/sharing/rooms`.
struct RoomSummary: Decodable, Equatable, Sendable, Identifiable {
    /// 6-character room code
    let roomId: String
    let hostUserId: String
    let supportVideo: Bool
    /// Everyone in the room, the host included
    let peerCount: Int

    var id: String { roomId }

    private enum CodingKeys: String, CodingKey {
        case roomId
        case hostUserId
        case supportVideo
        case peerCount
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        roomId = try container.decode(String.self, forKey: .roomId)
        // Documented as a string; also accept a JSON number
        if let id = try? container.decode(String.self, forKey: .hostUserId) {
            hostUserId = id
        } else {
            hostUserId = String(try container.decode(Int.self, forKey: .hostUserId))
        }
        supportVideo = try container.decodeIfPresent(Bool.self, forKey: .supportVideo) ?? false
        peerCount = try container.decodeIfPresent(Int.self, forKey: .peerCount) ?? 1
    }
}
