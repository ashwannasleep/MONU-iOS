import Foundation
import Amplify

final class AuthenticationManager: ObservableObject {
    // MARK: - Published state
    @Published var isAuthenticated = false
    @Published var currentUser: AuthUser?
    @Published var hasError = false
    @Published var errorMessage = ""
    @Published var displayName: String? = nil
    @Published var userEmail: String? = nil
    @Published var isSigningOut = false   // NEW
    @Published var shouldPresentLogin = false // Trigger UI to show login when forced sign-out

    /// Centralized handler to react to expired/invalid tokens and force logout
    func handleAuthenticationFailure(reason: String? = nil) async {
        print("🔐 Auth failure detected, forcing sign-out. Reason: \(reason ?? "unknown")")
        await signOut()
        await MainActor.run {
            self.shouldPresentLogin = true
        }
    }

    // MARK: - Session / status
    func checkAuthenticationStatus() async {
        print("🔍 Checking authentication status...")
        do {
            let session = try await Amplify.Auth.fetchAuthSession()
            print("Session fetched, isSignedIn: \(session.isSignedIn)")

            if session.isSignedIn {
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
                    self.shouldPresentLogin = true
                }
            }
        } catch {
            // A thrown error here is usually transient (offline launch, slow
            // network) — keep the stored session instead of forcing a
            // sign-out. Cognito reports a truly expired session via
            // isSignedIn == false, which the branch above already handles.
            print("Auth check failed (leaving session untouched):", error)
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.hasError = true
            }
        }
    }

    func restoreSession() async {
        print("🔄 Attempting to restore session...")
        do {
            let session = try await Amplify.Auth.fetchAuthSession()
            if session.isSignedIn {
                let user = try await Amplify.Auth.getCurrentUser()
                let storedName = UserDefaults.standard.string(forKey: "monu_name")

                if user.username.contains("@") {
                    UserDefaults.standard.set(user.username, forKey: "user_email")
                    print("📧 Stored email from username: \(user.username)")
                }
                await fetchAndStoreEmail()

                await MainActor.run {
                    self.isAuthenticated = true
                    self.currentUser = user
                    self.displayName = storedName
                    print("✅ Session restored successfully")
                }

            } else {
                await MainActor.run {
                    self.isAuthenticated = false
                    print("❌ No valid session to restore")
                }
            }
        } catch {
            // Same as checkAuthenticationStatus: don't destroy a keychain
            // session over a transient error.
            print("❌ Session restoration failed (leaving session untouched): \(error)")
        }
    }

    func saveDisplayName(_ name: String) {
        UserDefaults.standard.set(name, forKey: "monu_name")
        displayName = name
    }

    func clearError() {
        hasError = false
        errorMessage = ""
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

    // MARK: - Sign out (complete)
    /// Fully signs out: Google -> Cognito (server + local tokens) -> clear app state
    func signOut() async {
        await MainActor.run { isSigningOut = true }
        do {
            // Cognito sign-out with revoke + invalidate
            try await Amplify.Auth.signOut(
                options: .init(globalSignOut: true)
            )
            print("🚪 Amplify global sign-out + invalidate tokens succeeded")

            // Verify SDK state and clear local data
            let session = try await Amplify.Auth.fetchAuthSession()
            await MainActor.run {
                self.isAuthenticated = session.isSignedIn
                self.currentUser = nil
                self.displayName = nil
                self.userEmail = nil
                UserDefaults.standard.removeObject(forKey: "monu_name")
                UserDefaults.standard.removeObject(forKey: "user_email")
                print(self.isAuthenticated ? "⚠️ SDK still says signed in" : "✅ Fully signed out")
            }
        } catch {
            print("Sign out error: \(error)")
            await MainActor.run {
                self.errorMessage = "Failed to sign out: \(error.localizedDescription)"
                self.hasError = true
                self.isAuthenticated = false // fall back to logged-out UI
            }
        }
        await MainActor.run {
            isSigningOut = false
            shouldPresentLogin = true
        }
    }
}

