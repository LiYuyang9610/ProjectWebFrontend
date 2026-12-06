/// Access layer for the shared-room backend.
///
/// The backend is served from the same origin as the frontend: the gateway / reverse proxy forwards
/// `/api` to it, so requests use relative paths and need no CORS.
struct RoomAPI: Sendable {
    private static let basePath = "/api/room"

    private let http = HTTPClient(timeout: .seconds(10))

    /// Connectivity check. Returns the response whatever its status code, for display.
    func ping() async throws -> HTTPResponse {
        try await http.getResponse(Self.basePath + "/ping")
    }
}
