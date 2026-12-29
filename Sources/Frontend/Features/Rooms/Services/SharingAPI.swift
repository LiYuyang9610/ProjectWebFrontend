#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Failures reported by the sharing service (it answered, but not with success).
enum SharingError: Error, Equatable {
    /// 400: the invite code is empty
    case emptyCode
    /// 401: not signed in, or the session expired
    case notSignedIn
    /// 404: no such invite code
    case codeNotFound
    /// 409: the invite code was already redeemed
    case codeAlreadyRedeemed
    /// 410: the invite code has expired
    case codeExpired
    /// Any other non-2xx status
    case server(Int)
    /// 2xx but the body could not be decoded
    case invalidResponse

    var message: String {
        switch self {
        case .emptyCode: return "Please enter an invite code."
        case .notSignedIn: return "Your session has expired. Please log in again."
        case .codeNotFound: return "This invite code does not exist (HTTP 404)."
        case .codeAlreadyRedeemed: return "This invite code has already been redeemed."
        case .codeExpired: return "This invite code has expired."
        case .server(let status): return "Server error (HTTP \(status)). Please try again later."
        case .invalidResponse: return "The server sent an unexpected response."
        }
    }

    /// Message for any error thrown by `SharingAPI`.
    static func message(for error: any Error) -> String {
        switch error {
        case let error as SharingError: return error.message
        case let error as HTTPError: return error.message
        default: return "Something went wrong. Please try again."
        }
    }
}

/// Access layer for the sharing service (`/api/sharing`, same origin).
///
/// Authentication: the backend reads the JWT from the `auth_token` cookie, which same-origin `fetch`
/// and the WebSocket handshake send automatically. The frontend never sees the token.
struct SharingAPI: Sendable {
    static let basePath = "/api/sharing"
    /// WebRTC signaling (`CREATE_ROOM`, `JOIN_ROOM`, `OFFER` …)
    static let signalingPath = "/ws/sharing"

    static var signalingURL: String {
        Browser.webSocketURL(path: signalingPath)
    }

    private let http = HTTPClient(timeout: .seconds(10))

    private struct RedeemRequest: Encodable {
        let code: String
    }

    /// Current permissions and unexpired invite codes.
    func inviteStatus() async throws -> InviteStatus {
        try Self.decode(InviteStatus.self, from: await http.getResponse(Self.basePath + "/invites/me"))
    }

    /// Redeems an invite code (the backend trims it and ignores case).
    func redeem(code: String) async throws -> RedeemResult {
        let response = try await http.postResponse(Self.basePath + "/invites/redeem", json: RedeemRequest(code: code))
        return try Self.decode(RedeemResult.self, from: response, isRedeem: true)
    }

    /// Rooms currently live; empty when there are none.
    func rooms() async throws -> [RoomSummary] {
        try Self.decode([RoomSummary].self, from: await http.getResponse(Self.basePath + "/rooms"))
    }

    /// The raw `{ "iceServers": [...], "ttl": … }` body: passed to `RTCPeerConnection` as is.
    /// TURN credentials are only included when the user has `supportTurn`.
    func iceServersJSON() async throws -> String {
        let response = try await http.getResponse(Self.basePath + "/ice-servers")
        try Self.check(response)
        return response.body
    }

    private static func decode<T: Decodable>(_ type: T.Type, from response: HTTPResponse, isRedeem: Bool = false) throws -> T {
        try check(response, isRedeem: isRedeem)
        guard let value = try? JSONDecoder().decode(T.self, from: Data(response.body.utf8)) else {
            throw SharingError.invalidResponse
        }
        return value
    }

    /// - Parameter isRedeem: 400 / 404 / 409 / 410 describe the invite code only for the redeem
    ///   endpoint; elsewhere (e.g. a 404 because the gateway does not route the path) they are plain
    ///   server errors with their status code.
    private static func check(_ response: HTTPResponse, isRedeem: Bool = false) throws {
        switch (response.status, isRedeem) {
        case (200..<300, _): return
        case (401, _): throw SharingError.notSignedIn
        case (400, true): throw SharingError.emptyCode
        case (404, true): throw SharingError.codeNotFound
        case (409, true): throw SharingError.codeAlreadyRedeemed
        case (410, true): throw SharingError.codeExpired
        default: throw SharingError.server(response.status)
        }
    }
}
