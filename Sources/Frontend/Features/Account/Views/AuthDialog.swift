import ElementaryUI

/// Modal for logging in or creating an account. Closes on the backdrop, the × button or Escape.
@View
struct AuthDialog {
    var account: AccountStore
    var mode: AccountStore.AuthMode

    var body: some View {
        div(.class("fixed inset-0 z-50 flex items-start justify-center overflow-y-auto p-4 pt-20 sm:items-center sm:pt-4")) {
            // Backdrop: a sibling of the panel, so clicks inside the panel never reach it
            div(.class("fixed inset-0 bg-zinc-950/50 backdrop-blur-sm")) {}
                .onClick { account.closeDialog() }

            div(
                .custom(name: "role", value: "dialog"),
                .custom(name: "aria-modal", value: "true"),
                .class("relative w-full max-w-sm space-y-5 rounded-2xl border border-zinc-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-ink-850")
            ) {
                div(.class("flex items-start justify-between gap-4")) {
                    div(.class("space-y-1")) {
                        h2(.class("text-lg font-bold text-zinc-900 dark:text-white")) {
                            mode == .login ? "Welcome back" : "Create an account"
                        }
                        p(.class("text-sm text-zinc-500 dark:text-zinc-400")) {
                            mode == .login ? "Log in to join shared rooms." : "Sign up to create and join shared rooms."
                        }
                    }
                    button(
                        .type(.button),
                        .title("Close"),
                        .class("flex size-8 shrink-0 items-center justify-center rounded-lg text-lg text-zinc-400 transition hover:bg-zinc-100 hover:text-zinc-700 dark:hover:bg-white/5 dark:hover:text-zinc-200")
                    ) { "×" }
                        .onClick { account.closeDialog() }
                }

                AuthModeTabs(account: account, mode: mode)

                div(.class("space-y-3")) {
                    AuthField(
                        labelText: "Username",
                        hint: mode == .register ? "3–32 characters" : nil,
                        type: .text,
                        autocomplete: "username",
                        maxLength: AccountStore.usernameLength.upperBound,
                        text: #Binding(account.username),
                        onSubmit: { account.submit() }
                    )
                    AuthField(
                        labelText: "Password",
                        hint: mode == .register ? "6–64 characters" : nil,
                        type: .password,
                        autocomplete: mode == .login ? "current-password" : "new-password",
                        maxLength: AccountStore.passwordLength.upperBound,
                        text: #Binding(account.password),
                        onSubmit: { account.submit() }
                    )
                    if mode == .register {
                        AuthField(
                            labelText: "Confirm password",
                            hint: nil,
                            type: .password,
                            autocomplete: "new-password",
                            maxLength: AccountStore.passwordLength.upperBound,
                            text: #Binding(account.confirmPassword),
                            onSubmit: { account.submit() }
                        )
                        AuthField(
                            labelText: "Nickname",
                            hint: "Optional · defaults to your username",
                            type: .text,
                            autocomplete: "nickname",
                            maxLength: AccountStore.nicknameMaxLength,
                            text: #Binding(account.nickname),
                            onSubmit: { account.submit() }
                        )
                    }
                }

                if let error = account.formError {
                    p(.class("rounded-lg border border-rose-200 bg-rose-50 px-3 py-2 text-sm text-rose-700 dark:border-rose-500/30 dark:bg-rose-500/10 dark:text-rose-300")) { error }
                }

                button(
                    .type(.button),
                    .class("inline-flex w-full items-center justify-center gap-2 rounded-lg bg-gradient-to-br from-brand-500 to-fuchsia-500 px-5 py-2.5 text-sm font-semibold text-white shadow-lg shadow-brand-500/30 transition hover:brightness-110 disabled:cursor-not-allowed disabled:opacity-60")
                ) {
                    if account.isSubmitting {
                        Spinner()
                    }
                    mode == .login ? "Log in" : "Create account"
                }
                .attributes(.disabled, when: account.isSubmitting)
                .onClick { account.submit() }
            }
        }
    }
}

/// "Log in" / "Sign up" segmented switch.
@View
struct AuthModeTabs {
    var account: AccountStore
    var mode: AccountStore.AuthMode

    var body: some View {
        div(.class("grid grid-cols-2 gap-1 rounded-lg bg-zinc-100 p-1 dark:bg-white/5")) {
            AuthModeTab(text: "Log in", isActive: mode == .login) { account.switchMode(to: .login) }
            AuthModeTab(text: "Sign up", isActive: mode == .register) { account.switchMode(to: .register) }
        }
    }
}

@View
struct AuthModeTab {
    var text: String
    var isActive: Bool
    var action: () -> Void

    var body: some View {
        if isActive {
            button(.type(.button), .class("rounded-md bg-white py-1.5 text-sm font-semibold text-zinc-900 shadow-sm dark:bg-ink-700 dark:text-white")) { text }
                .onClick { action() }
        } else {
            button(.type(.button), .class("rounded-md py-1.5 text-sm font-medium text-zinc-500 transition hover:text-zinc-800 dark:text-zinc-400 dark:hover:text-zinc-200")) { text }
                .onClick { action() }
        }
    }
}

/// Labelled text input; Enter submits the form.
@View
struct AuthField {
    var labelText: String
    var hint: String?
    var type: HTMLAttribute<HTMLTag.input>.InputType
    var autocomplete: HTMLAttributeValue.AutoComplete
    var maxLength: Int
    var text: Binding<String>
    var onSubmit: () -> Void

    var body: some View {
        // The input sits inside the <label>, which associates them without ids
        label(.class("block space-y-1.5")) {
            span(.class("flex items-baseline justify-between gap-2 text-sm font-medium text-zinc-700 dark:text-zinc-300")) {
                span { labelText }
                if let hint {
                    span(.class("text-xs font-normal text-zinc-400 dark:text-zinc-500")) { hint }
                }
            }
            input(
                .type(type),
                .autocomplete(autocomplete),
                .maxlength(maxLength),
                .custom(name: "autocapitalize", value: "none"),
                .custom(name: "spellcheck", value: "false"),
                .class("w-full rounded-lg border border-zinc-300 bg-white px-3 py-2.5 text-sm text-zinc-900 focus:border-brand-500 focus:ring-4 focus:ring-brand-500/15 focus:outline-none dark:border-white/10 dark:bg-ink-900 dark:text-zinc-100 dark:focus:border-brand-400 dark:focus:ring-brand-400/20")
            )
            .bindValue(text)
            .onKeyDown { event in
                if event.key == "Enter" {
                    onSubmit()
                }
            }
        }
    }
}
