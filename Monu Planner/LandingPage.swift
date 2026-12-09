import SwiftUI
import Amplify
import AWSCognitoAuthPlugin

/// The first page when signed out: the wordmark and two ways in. A signed-in
/// user never sees it for more than a moment; the app opens straight to
/// Today.
struct LandingPageView: View {
    @EnvironmentObject var authManager: AuthenticationManager
    @Environment(\.monuTheme) private var theme
    /// Enters the main app.
    var onStart: () -> Void = {}

    @State private var authSheet: AuthModal.AuthMode?
    @State private var isCheckingSession = true
    @State private var appeared = false

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 10) {
                    Text("MONU")
                        .font(theme.serif(46, weight: .semibold))
                        .tracking(6)
                        .foregroundStyle(theme.ink)
                    Text("moment & you")
                        .font(theme.serif(18).italic())
                        .foregroundStyle(theme.inkSecondary)
                }

                Spacer()

                VStack(spacing: 6) {
                    Button {
                        authSheet = .signUp
                    } label: {
                        Text("Create an account")
                            .font(theme.sans(16.5, weight: .semibold))
                            .foregroundStyle(theme.background)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(theme.ink)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        authSheet = .signIn
                    } label: {
                        Text("Sign in")
                            .font(theme.sans(16.5, weight: .medium))
                            .foregroundStyle(theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .disabled(authManager.isSigningOut)
                .opacity(isCheckingSession ? 0 : 1)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
            .opacity(appeared ? 1 : 0)
        }
        .sheet(item: $authSheet) { mode in
            AuthModal(
                initialMode: mode,
                onSignIn: { _, _ in enterIfSignedIn() },
                onSignUp: { _, _, _ in enterIfSignedIn() },
                onClose: { authSheet = nil }
            )
            .environment(\.monuTheme, theme)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.5)) { appeared = true }
            checkExistingSession()
        }
        .animation(.easeOut(duration: 0.3), value: isCheckingSession)
    }

    // MARK: - Session

    private func checkExistingSession() {
        Task {
            let signedIn = (try? await Amplify.Auth.fetchAuthSession().isSignedIn) ?? false
            if signedIn {
                await enter()
            } else {
                await MainActor.run { isCheckingSession = false }
            }
        }
    }

    /// Called by the sign-in sheet once Amplify reports a signed-in user
    /// (sign in, sign up, or code verification). The sheet has already done
    /// the account work; this only opens the app.
    private func enterIfSignedIn() {
        Task {
            let signedIn = (try? await Amplify.Auth.fetchAuthSession().isSignedIn) ?? false
            if signedIn { await enter() }
        }
    }

    private func enter() async {
        let name = await displayName()
        UserDefaults.standard.set(name, forKey: "monu_name")
        await MainActor.run {
            authManager.isAuthenticated = true
            onStart()
        }
        await authManager.checkAuthenticationStatus()
    }

    private func displayName() async -> String {
        if let stored = UserDefaults.standard.string(forKey: "monu_name"), !stored.isEmpty {
            return stored
        }
        guard let attributes = try? await Amplify.Auth.fetchUserAttributes() else { return "" }
        if let name = attributes.first(where: { $0.key == .name })?.value, !name.isEmpty {
            return name
        }
        return ""
    }
}
