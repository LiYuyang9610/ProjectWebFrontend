import JavaScriptKit
import Reactivity

/// Sign-in state plus the login / sign-up dialog and the account menu.
///
/// Nothing is persisted on the frontend: the session is the backend's HttpOnly cookie, and
/// `restoreSession()` asks `/api/user/me` who we are at startup.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class AccountStore: @unchecked Sendable {
    enum Session: Equatable, Sendable {
        /// Waiting for `/me` at startup
        case checking
        case signedOut
        case signedIn(UserProfile)
    }

    enum AuthMode: Equatable, Sendable {
        case login
        case register
    }

    /// Wraps the avatar button and its menu: pointer presses outside it close the menu.
    static let menuElementID = "account-menu"

    // Limits enforced by the backend (lengths in UTF-16 code units, like Java's String.length)
    static let usernameLength = 3...32
    static let passwordLength = 6...64
    static let nicknameMaxLength = 50

    private(set) var session: Session = .checking
    /// The open dialog's mode; nil when the dialog is closed
    private(set) var dialogMode: AuthMode?
    private(set) var isMenuOpen = false

    // Form fields (bound to the inputs)
    var username = ""
    var password = ""
    var confirmPassword = ""
    var nickname = ""

    private(set) var isSubmitting = false
    private(set) var formError: String?
    private(set) var isLoggingOut = false
    private(set) var menuError: String?

    /// Called after a successful log-out, so other modules can drop per-account state.
    @ReactiveIgnored var onSignedOut: (() -> Void)? = nil

    private let api = AccountAPI()
    private let submitTask = LatestTask()
    private let logoutTask = LatestTask()

    var user: UserProfile? {
        if case .signedIn(let user) = session { return user }
        return nil
    }

    // MARK: - Session

    /// Asks the backend for the current user (driven by the root view's `.task`).
    /// Any failure leaves the app signed out; the cookie, if any, is untouched.
    func restoreSession() async {
        let user: UserProfile?
        do {
            user = try await api.currentUser()
        } catch is CancellationError {
            return
        } catch {
            user = nil
        }
        // A login that finished meanwhile wins
        guard session == .checking else { return }
        if let user {
            session = .signedIn(user)
        } else {
            session = .signedOut
        }
    }

    // MARK: - Dialog

    func openDialog(_ mode: AuthMode) {
        isMenuOpen = false
        resetForm()
        dialogMode = mode
    }

    func switchMode(to mode: AuthMode) {
        guard dialogMode != nil, mode != dialogMode, !isSubmitting else { return }
        dialogMode = mode
        formError = nil
        confirmPassword = ""
    }

    func closeDialog() {
        submitTask.cancel()
        isSubmitting = false
        dialogMode = nil
        resetForm()
    }

    func submit() {
        guard let mode = dialogMode, !isSubmitting else { return }
        if let problem = validationProblem(for: mode) {
            formError = problem
            return
        }
        formError = nil
        isSubmitting = true

        let username = username.trimmed
        let password = password
        let nickname = nickname.trimmed.isEmpty ? nil : nickname.trimmed
        submitTask.run {
            await self.performSubmit(mode: mode, username: username, password: password, nickname: nickname)
        }
    }

    private func performSubmit(mode: AuthMode, username: String, password: String, nickname: String?) async {
        do {
            let user: UserProfile
            switch mode {
            case .login:
                user = try await api.login(username: username, password: password)
            case .register:
                user = try await api.register(username: username, password: password, nickname: nickname)
            }
            session = .signedIn(user)
            isSubmitting = false
            dialogMode = nil
            resetForm()
        } catch is CancellationError {
            // The dialog was closed; `closeDialog` already reset the state
        } catch {
            formError = Self.message(for: error, mode: mode)
            isSubmitting = false
        }
    }

    private func resetForm() {
        username = ""
        password = ""
        confirmPassword = ""
        nickname = ""
        formError = nil
    }

    /// Mirrors the backend's checks so most mistakes are reported without a round trip.
    private func validationProblem(for mode: AuthMode) -> String? {
        let username = username.trimmed
        switch mode {
        case .login:
            if username.isEmpty || password.trimmed.isEmpty {
                return "Please enter your username and password."
            }
        case .register:
            if !Self.usernameLength.contains(username.utf16.count) {
                return "Username must be \(Self.usernameLength.lowerBound)–\(Self.usernameLength.upperBound) characters."
            }
            if password.trimmed.isEmpty || !Self.passwordLength.contains(password.utf16.count) {
                return "Password must be \(Self.passwordLength.lowerBound)–\(Self.passwordLength.upperBound) characters."
            }
            if password != confirmPassword {
                return "The two passwords do not match."
            }
            if nickname.trimmed.utf16.count > Self.nicknameMaxLength {
                return "Nickname must be at most \(Self.nicknameMaxLength) characters."
            }
        }
        return nil
    }

    private static func message(for error: any Error, mode: AuthMode) -> String {
        switch error {
        case AccountError.invalidInput:
            return mode == .login
                ? "Please enter your username and password."
                : "Please check the username and password requirements."
        case AccountError.invalidCredentials:
            return "Incorrect username or password."
        case AccountError.accountDisabled:
            return "This account has been disabled."
        case AccountError.usernameTaken:
            return "That username is already taken."
        case AccountError.server(let status):
            return "Server error (HTTP \(status)). Please try again later."
        case AccountError.invalidResponse:
            return "The server sent an unexpected response."
        case let error as HTTPError:
            return error.message
        default:
            return "Something went wrong. Please try again."
        }
    }

    // MARK: - Account menu

    func toggleMenu() {
        isMenuOpen.toggle()
        menuError = nil
    }

    func closeMenu() {
        guard isMenuOpen else { return }
        isMenuOpen = false
        menuError = nil
    }

    /// The session cookie is HttpOnly, so only the backend can clear it: if the request fails the
    /// user stays signed in (a reload would sign them back in anyway) and the error is shown.
    func logout() {
        guard user != nil, !isLoggingOut else { return }
        isLoggingOut = true
        menuError = nil
        logoutTask.run {
            do {
                try await self.api.logout()
                self.session = .signedOut
                self.isMenuOpen = false
                self.onSignedOut?()
            } catch is CancellationError {
                // Not reachable today: nothing cancels the logout task
            } catch {
                self.menuError = Self.message(for: error, mode: .login)
            }
            self.isLoggingOut = false
        }
    }

    // MARK: - Global input

    /// Closes the menu on a pointer press outside it, and the menu or dialog on Escape
    /// (driven by the root view's `.task`).
    func observeDismissals() async {
        guard let document = Browser.window.document.object else { return }
        enum Dismissal: Sendable {
            case outsidePress
            case escape
        }
        let dismissals = AsyncStream<Dismissal>(bufferingPolicy: .bufferingNewest(8)) { continuation in
            let pointerListener = JSEventListener(target: document, event: "pointerdown") { event in
                // The menu only exists in the DOM while open
                guard let menu = Browser.element(id: Self.menuElementID) else { return }
                if let target = event.object?["target"].object, menu.contains!(target).boolean == true {
                    return
                }
                continuation.yield(.outsidePress)
            }
            let keyListener = JSEventListener(target: document, event: "keydown") { event in
                if event.object?["key"].string == "Escape" {
                    continuation.yield(.escape)
                }
            }
            continuation.onTermination = { _ in
                pointerListener.remove()
                keyListener.remove()
            }
        }

        for await dismissal in dismissals {
            switch dismissal {
            case .outsidePress:
                closeMenu()
            case .escape:
                if dialogMode != nil {
                    closeDialog()
                } else {
                    closeMenu()
                }
            }
        }
    }
}
