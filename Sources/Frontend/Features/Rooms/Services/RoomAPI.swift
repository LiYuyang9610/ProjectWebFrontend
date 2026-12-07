/// Access layer for the shared-room backend.
///
/// The backend is served from the same origin as the frontend: the gateway / reverse proxy forwards
/// `/api` to it, so requests use relative paths and need no CORS.
struct RoomAPI: Sendable {
    static let basePath = "/api/room"
    /// WebSocket echo test endpoint: the server sends every message back unchanged
    static let echoSocketPath = "/ws/room"

    static var echoSocketURL: String {
        Browser.webSocketURL(path: echoSocketPath)
    }

    private let http = HTTPClient(timeout: .seconds(10))

    /// Connectivity check. Returns the response whatever its status code, for display.
    func ping() async throws -> HTTPResponse {
        try await http.getResponse(Self.basePath + "/ping")
    }

    /// Opens the echo test socket; nil if the browser cannot create it.
    func openEchoSocket() -> WebSocketConnection? {
        WebSocketConnection(url: Self.echoSocketURL)
    }

    /// Checks that the backend can reach its database. Returns the response whatever its status code.
    func checkDatabase() async throws -> HTTPResponse {
        try await http.getResponse(Self.basePath + "/db/db-check")
    }

    /// e.g. "/api/room/ice-servers?uuid=…"
    static func iceServersPath(sessionID: String) -> String {
        var query = QueryItems()
        query.add("uuid", sessionID)
        return basePath + "/ice-servers?" + query.encoded
    }

    /// STUN / TURN servers (with short-lived TURN credentials) for the WebRTC session `sessionID`.
    /// Returns the response whatever its status code.
    func iceServers(sessionID: String) async throws -> HTTPResponse {
        try await http.getResponse(Self.iceServersPath(sessionID: sessionID))
    }
}
