import Foundation
import Amplify
import AWSCognitoAuthPlugin

final class AuthenticationManager: ObservableObject {
    // MARK: - Published state
    @Published var isAuthenticated = false
    @Published var currentUser: AuthUser?
    @Published var hasError = false
    @Published var errorMessage = ""
    @Published var displayName: String? = nil
    @Published var userEmail: String? = nil
    @Published var isSigningOut = false
    /// The session ended without the user signing out (the refresh token
    /// was revoked or expired). The sign-in page says so.
    @Published var sessionEnded = false

    private var sessionWatch: UnsubscribeToken?
    private var isEndingSession = false
    /// The account whose session ended, so its local data is kept only if
    /// the same account signs back in.
    private static let endedSessionUserKey = "monu_ended_session_user"

    init() {
        #if DEBUG
        // Shows the sign-in page as it looks after a session ended.
        sessionEnded = ProcessInfo.processInfo.arguments.contains("-monuSessionEnded")
        #endif
    }

    // MARK: - Session / status
    func checkAuthenticationStatus() async {
        print("🔍 Checking authentication status...")
        await MainActor.run { watchForExpiredSession() }
        do {
            let session = try await Amplify.Auth.fetchAuthSession()
            print("Session fetched, isSignedIn: \(session.isSignedIn)")

            if Self.isExpired(session) {
                await endExpiredSession()
            } else if session.isSignedIn {
                let user = try await Amplify.Auth.getCurrentUser()
                print("Current Amplify user: \(user.username)")

                // Load stored display name
                let storedName = UserDefaults.standard.string(forKey: "monu_name")

                // Store email if username looks like an email
                if user.username.contains("@") {
                    UserDefaults.standard.set(user.username, forKey: "user_email")
                    print("📧 Stored email from username: \(user.username)")
                }

                await fetchAndStoreEmail()

                await MainActor.run {
                    self.isAuthenticated = true
                    self.currentUser = user
                    self.displayName = storedName
                }

            } else {
                await MainActor.run {
                    self.isAuthenticated = false
                    self.currentUser = nil
                    self.displayName = nil
                }
            }
        } catch {
            // A thrown error here is usually transient (offline launch, slow
            // network): keep the stored session instead of forcing a
            // sign-out. A dead session is caught above by isExpired.
            print("Auth check failed (leaving session untouched):", error)
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.hasError = true
            }
        }
    }

    // MARK: - Expired session

    /// Amplify keeps reporting isSignedIn after the refresh token stops
    /// working, with the tokens failing as .sessionExpired. Every request
    /// then fails. Offline is a different error, so it does not count.
    static func isExpired(_ session: AuthSession) -> Bool {
        guard session.isSignedIn,
              let cognito = session as? AWSAuthCognitoSession,
              case .failure(let error) = cognito.getCognitoTokens(),
              case .sessionExpired = error else { return false }
        return true
    }

    /// Amplify announces an expired session on the Hub whenever a session
    /// fetch finds one, including the fetch behind every API request, so
    /// this catches it in the middle of use too.
    @MainActor
    private func watchForExpiredSession() {
        guard sessionWatch == nil else { return }
        sessionWatch = Amplify.Hub.listen(
            to: .auth,
            eventName: HubPayload.EventName.Auth.sessionExpired
        ) { [weak self] _ in
            Task {
                guard let self,
                      let session = try? await Amplify.Auth.fetchAuthSession(),
                      Self.isExpired(session) else { return }
                await self.endExpiredSession()
            }
        }
    }

    /// Back to the sign-in page with a note. Only this device's dead tokens
    /// are cleared; the account's local data stays for when it signs back in.
    func endExpiredSession() async {
        let shouldRun = await MainActor.run { () -> Bool in
            guard !isEndingSession else { return false }
            isEndingSession = true
            isSigningOut = true
            return true
        }
        guard shouldRun else { return }

        if let user = try? await Amplify.Auth.getCurrentUser() {
            UserDefaults.standard.set(user.userId, forKey: Self.endedSessionUserKey)
        }
        _ = await Amplify.Auth.signOut()
        print("🔒 Session expired; signed out on this device")

        await MainActor.run {
            isAuthenticated = false
            currentUser = nil
            sessionEnded = true
            isSigningOut = false
            isEndingSession = false
        }
    }

    /// Call on every entry into the app. If a different account signs in
    /// after a session ended, the previous account's local data goes first.
    static func releaseEndedSessionData() async {
        let defaults = UserDefaults.standard
        guard let previous = defaults.string(forKey: endedSessionUserKey),
              let user = try? await Amplify.Auth.getCurrentUser() else { return }
        defaults.removeObject(forKey: endedSessionUserKey)
        if user.userId != previous {
            await MainActor.run { MONUStore.clearLocalAccountData() }
        }
    }

    // MARK: - Helpers
    private func fetchAndStoreEmail() async {
        do {
            let attrs = try await Amplify.Auth.fetchUserAttributes()
            if let emailAttr = attrs.first(where: { $0.key == .email }), !emailAttr.value.isEmpty {
                UserDefaults.standard.set(emailAttr.value, forKey: "user_email")
                await MainActor.run { self.userEmail = emailAttr.value }
                print("📧 Stored email from attributes: \(emailAttr.value)")
            }
        } catch {
            print("⚠️ fetchUserAttributes failed: \(error)")
        }
    }

    // MARK: - Sign out
    /// Signs out of this device only: revokes this device's refresh token
    /// and clears local account data. Other devices stay signed in.
    func signOut() async {
        await MainActor.run { isSigningOut = true }
        let result = await Amplify.Auth.signOut()
        if let cognito = result as? AWSCognitoSignOutResult, case .failed(let error) = cognito {
            // Nothing was cleared, so the session is still live.
            print("Sign out error: \(error)")
            await MainActor.run {
                self.errorMessage = "Couldn't sign out: \(error.localizedDescription)"
                self.hasError = true
                self.isSigningOut = false
            }
            return
        }
        // .complete, or .partial (a server step failed, e.g. offline): the
        // tokens on this device are gone either way.
        UserDefaults.standard.removeObject(forKey: Self.endedSessionUserKey)
        await MainActor.run {
            self.isAuthenticated = false
            self.currentUser = nil
            self.displayName = nil
            self.userEmail = nil
            self.sessionEnded = false
            MONUStore.clearLocalAccountData()
            self.isSigningOut = false
        }
    }
}

