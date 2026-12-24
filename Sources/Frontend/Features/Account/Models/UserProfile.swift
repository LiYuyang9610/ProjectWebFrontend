/// The signed-in user, as returned by the user service (`UserProfileResponse`).
struct UserProfile: Decodable, Equatable, Sendable {
    /// UUID
    let id: String
    let username: String
    /// Defaults to the username on the backend when none was given at sign-up
    let nickname: String
    /// "USER" or "ADMIN"
    let role: String
    /// Whether a membership is currently active
    let vip: Bool
    /// Membership end (ISO-8601, UTC); nil for non-members
    let vipExpiresAt: String?

    var displayName: String {
        nickname.trimmed.isEmpty ? username : nickname
    }

    /// First character of the display name, uppercased, for the avatar.
    var initial: String {
        displayName.trimmed.first.map { String($0).uppercased() } ?? "?"
    }
}
