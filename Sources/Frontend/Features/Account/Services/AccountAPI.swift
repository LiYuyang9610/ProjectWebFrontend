#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Failures reported by the user service (it answered, but not with success).
enum AccountError: Error, Equatable {
    /// 400: missing field or length / blank check failed
    case invalidInput
    /// 401: unknown username, wrong password, or not signed in
    case invalidCredentials
    /// 403: the account is disabled
    case accountDisabled
    /// 409: the username is already registered
    case usernameTaken
    /// Any other non-2xx status
    case server(Int)
    /// 2xx but the body is not a valid `UserProfileResponse`
    case invalidResponse
}

/// Access layer for the user service (`/api/user`, same origin).
///
/// The session lives in the `auth_token` cookie (HttpOnly, 30 days), set and cleared by the backend
/// through `Set-Cookie`. The frontend never sees or stores the token: same-origin `fetch` sends the
/// cookie automatically.
struct AccountAPI: Sendable {
    static let basePath = "/api/user"

    private let http = HTTPClient(timeout: .seconds(10))

    private struct LoginRequest: Encodable {
        let username: String
        let password: String
    }

    private struct RegisterRequest: Encodable {
        let username: String
        let password: String
        /// Omitted from the JSON when nil; the backend then uses the username
        let nickname: String?
    }

    /// The user of the current session, or nil when not signed in (401) or the account is disabled (403).
    func currentUser() async throws -> UserProfile? {
        do {
            return try Self.profile(from: await http.getResponse(Self.basePath + "/me"))
        } catch AccountError.invalidCredentials, AccountError.accountDisabled {
            return nil
        }
    }

    /// Signs in; the backend sets the session cookie.
    func login(username: String, password: String) async throws -> UserProfile {
        let body = LoginRequest(username: username, password: password)
        return try Self.profile(from: await http.postResponse(Self.basePath + "/login", json: body))
    }

    /// Creates the account and signs in; the backend sets the session cookie.
    func register(username: String, password: String, nickname: String?) async throws -> UserProfile {
        let body = RegisterRequest(username: username, password: password, nickname: nickname)
        return try Self.profile(from: await http.postResponse(Self.basePath + "/register", json: body))
    }

    /// Signs out; the backend expires the session cookie.
    func logout() async throws {
        let response = try await http.postResponse(Self.basePath + "/logout")
        guard response.isSuccess else { throw AccountError.server(response.status) }
    }

    private static func profile(from response: HTTPResponse) throws -> UserProfile {
        switch response.status {
        case 200..<300:
            guard let profile = try? JSONDecoder().decode(UserProfile.self, from: Data(response.body.utf8)) else {
                throw AccountError.invalidResponse
            }
            return profile
        case 400: throw AccountError.invalidInput
        case 401: throw AccountError.invalidCredentials
        case 403: throw AccountError.accountDisabled
        case 409: throw AccountError.usernameTaken
        default: throw AccountError.server(response.status)
        }
    }
}
