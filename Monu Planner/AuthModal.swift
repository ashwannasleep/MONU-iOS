import SwiftUI
import Amplify
import AWSCognitoAuthPlugin

/// Sign in, create an account, verify the email code, or reset a password,
/// on one paper sheet.
struct AuthModal: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.monuTheme) private var theme

    @State private var mode: AuthMode
    @State private var email = ""
    @State private var password = ""
    @State private var fullName = ""
    @State private var resetCode = ""
    @State private var newPassword = ""
    @State private var verificationCode = ""
    @State private var message = ""
    @State private var loading = false

    let onSignIn: (String, String) -> Void
    let onSignUp: (String, String, String) -> Void
    let onClose: () -> Void

    enum AuthMode: String, CaseIterable, Identifiable {
        var id: String { rawValue }

        case signIn = "Sign in"
        case signUp = "Create an account"
        case verification = "Check your email"
        case forgotPassword = "Reset password"
        case resetPassword = "New password"
    }

    init(
        initialMode: AuthMode = .signIn,
        onSignIn: @escaping (String, String) -> Void,
        onSignUp: @escaping (String, String, String) -> Void,
        onClose: @escaping () -> Void
    ) {
        self._mode = State(initialValue: initialMode)
        self.onSignIn = onSignIn
        self.onSignUp = onSignUp
        self.onClose = onClose
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if mode == .forgotPassword || mode == .resetPassword {
                    Button("Back") { mode = .signIn }
                        .font(theme.sans(16))
                        .foregroundStyle(theme.inkSecondary)
                }
                Spacer()
                Button("Cancel") { dismiss(); onClose() }
                    .font(theme.sans(16))
                    .foregroundStyle(theme.inkSecondary)
            }
            .frame(height: 44)
            .padding(.bottom, 18)

            Text(mode.rawValue)
                .font(theme.serif(30, weight: .semibold))
                .foregroundStyle(theme.ink)

            if let subtitle {
                Text(subtitle)
                    .font(theme.sans(15))
                    .foregroundStyle(theme.inkSecondary)
                    .lineSpacing(3)
                    .padding(.top, 8)
            }

            formContent
                .padding(.top, 26)

            if !message.isEmpty {
                Text(message)
                    .font(theme.sans(14))
                    .foregroundStyle(isSuccessMessage ? theme.accentText : MONUTaskPriority.high.color)
                    .lineSpacing(2)
                    .padding(.top, 14)
            }

            primaryButton
                .padding(.top, 26)

            links
                .padding(.top, 16)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.background.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .animation(.easeOut(duration: 0.2), value: mode)
        .animation(.easeOut(duration: 0.2), value: message)
        .onChange(of: mode) { _, _ in message = "" }
    }

    private var subtitle: String? {
        switch mode {
        case .signIn, .signUp: nil
        case .verification: "Enter the code we sent to \(emailTrimmed)."
        case .forgotPassword: "We'll email you a code to reset it."
        case .resetPassword: "Enter the code from your email and a new password."
        }
    }

    private var isSuccessMessage: Bool {
        message.contains("successfully") || message.contains("sent") || message.contains("verified") || message.contains("created")
    }

    @ViewBuilder
    private var formContent: some View {
        VStack(spacing: 6) {
            switch mode {
            case .signIn:
                AuthField(label: "Email", text: $email, kind: .email, onSubmit: submitIfReady)
                AuthField(label: "Password", text: $password, kind: .password, onSubmit: submitIfReady)
            case .signUp:
                AuthField(label: "Name", text: $fullName, kind: .name, onSubmit: submitIfReady)
                AuthField(label: "Email", text: $email, kind: .email, onSubmit: submitIfReady)
                AuthField(label: "Password", text: $password, kind: .newPassword, onSubmit: submitIfReady)
            case .verification:
                AuthField(label: "Code", text: $verificationCode, kind: .code, onSubmit: submitIfReady)
            case .forgotPassword:
                AuthField(label: "Email", text: $email, kind: .email, onSubmit: submitIfReady)
            case .resetPassword:
                AuthField(label: "Code", text: $resetCode, kind: .code, onSubmit: submitIfReady)
                AuthField(label: "New password", text: $newPassword, kind: .newPassword, onSubmit: submitIfReady)
            }
        }
    }

    private var primaryButton: some View {
        Button(action: submitIfReady) {
            ZStack {
                if loading {
                    ProgressView().tint(theme.background)
                } else {
                    Text(submitButtonTitle)
                        .font(theme.sans(16.5, weight: .semibold))
                }
            }
            .foregroundStyle(theme.background)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(theme.ink)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(isSubmitDisabled && !loading ? 0.35 : 1)
        }
        .buttonStyle(.plain)
        .disabled(loading || isSubmitDisabled)
    }

    @ViewBuilder
    private var links: some View {
        VStack(alignment: .leading, spacing: 12) {
            if mode == .signIn {
                linkButton("Forgot password?") {
                    password = ""
                    mode = .forgotPassword
                }
            }
            if mode == .signIn || mode == .signUp {
                HStack(spacing: 5) {
                    Text(mode == .signIn ? "New to MONU?" : "Already have an account?")
                        .font(theme.sans(15))
                        .foregroundStyle(theme.inkSecondary)
                    linkButton(mode == .signIn ? "Create an account" : "Sign in") {
                        password = ""
                        mode = (mode == .signIn ? .signUp : .signIn)
                    }
                }
            }
        }
    }

    private func linkButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(theme.sans(15, weight: .semibold))
            .foregroundStyle(theme.ink)
            .buttonStyle(.plain)
    }

    private func submitIfReady() {
        guard !loading, !isSubmitDisabled else { return }
        if mode == .forgotPassword {
            handleSendCode()
        } else {
            handleSubmit()
        }
    }

    // MARK: - Computed

    private var submitButtonTitle: String {
        switch mode {
        case .signIn: return "Sign in"
        case .signUp: return "Create account"
        case .verification: return "Verify"
        case .forgotPassword: return "Send code"
        case .resetPassword: return "Save password"
        }
    }

    private var isSubmitDisabled: Bool {
        switch mode {
        case .signIn:
            return emailTrimmed.isEmpty || password.isEmpty
        case .signUp:
            return emailTrimmed.isEmpty || password.isEmpty
        case .verification:
            return verificationCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .resetPassword:
            return emailTrimmed.isEmpty
                || resetCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || newPassword.isEmpty
        case .forgotPassword:
            return emailTrimmed.isEmpty
        }
    }

    private var emailTrimmed: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: - Actions
    private func handleSendCode() {
        guard !emailTrimmed.isEmpty else {
            message = "Please enter your email address"
            return
        }
        Task {
            await MainActor.run { loading = true; message = "" }
            do {
                _ = try await Amplify.Auth.resetPassword(for: emailTrimmed)
                await MainActor.run {
                    mode = .resetPassword
                    message = "Code sent! Check your email."
                    loading = false
                }
            } catch {
                await MainActor.run {
                    message = messageForAuthError(error, context: .forgotPassword)
                    loading = false
                }
            }
        }
    }

    private func handleSubmit() {
        Task { await performSubmit() }
    }

    private func performSubmit() async {
        await MainActor.run { loading = true; message = "" }
        do {
            switch mode {
            case .signIn:
                // Check if already signed in to avoid invalid state error.
                // An expired session still counts as signed in: clear its
                // dead tokens and sign in fresh.
                let currentSession = try await Amplify.Auth.fetchAuthSession()
                if AuthenticationManager.isExpired(currentSession) {
                    _ = await Amplify.Auth.signOut()
                } else if currentSession.isSignedIn {
                    await MainActor.run {
                        loading = false
                        message = "You are already signed in. Please refresh the app."
                    }
                    return
                }
                
                let res = try await Amplify.Auth.signIn(username: emailTrimmed, password: password)
                if res.isSignedIn {
                    UserDefaults.standard.set(emailTrimmed, forKey: "user_email")
                    await MainActor.run {
                        loading = false
                        onSignIn(emailTrimmed, password)
                        dismiss(); onClose()
                    }
                } else {
                    await MainActor.run {
                        loading = false
                        message = "Sign in not completed. Please try again."
                    }
                }

            case .signUp:
                var attrs: [AuthUserAttribute] = [AuthUserAttribute(.email, value: emailTrimmed)]
                let trimmedName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedName.isEmpty { attrs.append(AuthUserAttribute(.name, value: trimmedName)) }

                let options = AuthSignUpRequest.Options(userAttributes: attrs)
                let signUpRes = try await Amplify.Auth.signUp(
                    username: emailTrimmed,
                    password: password,
                    options: options
                )

                if !trimmedName.isEmpty { UserDefaults.standard.set(trimmedName, forKey: "monu_name") }
                UserDefaults.standard.set(emailTrimmed, forKey: "user_email")

                switch signUpRes.nextStep {
                case .confirmUser: // destination type varies by SDK; don't pattern-match fields
                    await MainActor.run {
                        loading = false
                        mode = .verification
                        message = ""
                    }

                case .done:
                    let signInRes = try await Amplify.Auth.signIn(username: emailTrimmed, password: password)
                    await MainActor.run {
                        loading = false
                        if signInRes.isSignedIn {
                            onSignUp(emailTrimmed, password, trimmedName)
                            dismiss(); onClose()
                        } else {
                            message = "Account created. Please sign in."
                            mode = .signIn
                        }
                    }

                @unknown default:
                    await MainActor.run {
                        loading = false
                        mode = .verification
                        message = ""
                    }
                }

            case .forgotPassword:
                break // handled in handleSendCode()

            case .verification:
                _ = try await Amplify.Auth.confirmSignUp(
                    for: emailTrimmed,
                    confirmationCode: verificationCode.trimmingCharacters(in: .whitespacesAndNewlines)
                )
                
                // Check if already signed in to avoid invalid state error
                let currentSession = try await Amplify.Auth.fetchAuthSession()
                if currentSession.isSignedIn {
                    await MainActor.run {
                        loading = false
                        let displayName = UserDefaults.standard.string(forKey: "monu_name") ?? emailTrimmed
                        onSignUp(emailTrimmed, password, displayName)
                        dismiss(); onClose()
                    }
                    return
                }
                
                let signInRes = try await Amplify.Auth.signIn(username: emailTrimmed, password: password)
                await MainActor.run {
                    loading = false
                    if signInRes.isSignedIn {
                        let displayName = UserDefaults.standard.string(forKey: "monu_name") ?? emailTrimmed
                        onSignUp(emailTrimmed, password, displayName)
                        dismiss(); onClose()
                    } else {
                        message = "Account verified. Please sign in."
                        mode = .signIn
                    }
                }

            case .resetPassword:
                _ = try await Amplify.Auth.confirmResetPassword(
                    for: emailTrimmed,
                    with: newPassword,
                    confirmationCode: resetCode.trimmingCharacters(in: .whitespacesAndNewlines)
                )
                await MainActor.run {
                    message = "Password reset successfully! You can now sign in."
                    mode = .signIn
                    password = ""; newPassword = ""; resetCode = ""
                    loading = false
                }
            }
        } catch {
            await MainActor.run {
                message = messageForAuthError(error, context: mode)
                loading = false
            }
        }
    }

    // MARK: - Error mapping
    private func messageForAuthError(_ error: Error, context: AuthMode) -> String {
        if let authError = error as? AuthError {
            switch authError {
            case .service(let message, let suggestion, let underlying):
                let full = [message, suggestion, underlying?.localizedDescription].compactMap { $0 }.joined(separator: " ")
                if full.localizedCaseInsensitiveContains("UsernameExistsException") {
                    return "An account with that email already exists. Try signing in."
                }
                if full.localizedCaseInsensitiveContains("UserNotFoundException") {
                    return "No account found for that email. Double-check it or sign up."
                }
                if full.localizedCaseInsensitiveContains("NotAuthorizedException")
                    || full.localizedCaseInsensitiveContains("incorrect username or password") {
                    return "Incorrect email or password. Try again or reset your password."
                }
                if full.localizedCaseInsensitiveContains("UserNotConfirmedException") {
                    return "Your email isn’t confirmed yet. Check your inbox for the verification code."
                }
                return message.isEmpty ? "Something went wrong. Please try again." : message

            case .invalidState:
                return "Authentication state conflict detected. Please sign out and try again, or restart the app."
            case .notAuthorized:
                return "Incorrect email or password. Try again or reset your password."
            default:
                return authError.errorDescription
            }
        }
        return error.localizedDescription.isEmpty ? "Unexpected error. Please try again." : error.localizedDescription
    }
}

// MARK: - Field

/// A label above an underlined field, like a line on a form.
private struct AuthField: View {
    enum Kind { case name, email, password, newPassword, code }

    @Environment(\.monuTheme) private var theme
    let label: String
    @Binding var text: String
    let kind: Kind
    var onSubmit: () -> Void = {}
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(theme.sans(13, weight: .medium))
                .foregroundStyle(theme.inkSecondary)

            field
                .font(theme.sans(17))
                .foregroundStyle(theme.ink)
                .focused($focused)
                .onSubmit(onSubmit)
                .padding(.vertical, 8)

            Rectangle()
                .fill(focused ? theme.ink : theme.lineStrong)
                .frame(height: focused ? 1.5 : 1)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }

    @ViewBuilder
    private var field: some View {
        switch kind {
        case .password, .newPassword:
            SecureField("", text: $text)
                .textContentType(kind == .password ? .password : .newPassword)
        case .email:
            TextField("", text: $text)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .code:
            TextField("", text: $text)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
        case .name:
            TextField("", text: $text)
                .textContentType(.name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
        }
    }
}

#Preview {
    AuthModal(
        initialMode: .signIn,
        onSignIn: { _, _ in },
        onSignUp: { _, _, _ in },
        onClose: {}
    )
}
