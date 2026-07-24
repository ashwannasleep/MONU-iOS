import SwiftUI
import Amplify
import AWSCognitoAuthPlugin
import AWSAPIPlugin
import UserNotifications
import GoogleSignIn

extension Notification.Name {
    static let welcomeCompleted = Notification.Name("welcomeCompleted")
}

@main
struct MonuPlannerApp: App {
    @StateObject private var authManager = AuthenticationManager()
    @StateObject private var themeManager = ThemeManager.shared
    @State private var amplifyConfigured = false
    @State private var initializationError: String?
    @State private var hasSeenWelcome = UserDefaults.standard.bool(forKey: "hasSeenWelcome")

    static var hasConfiguredAmplify = false

    init() {
        UNUserNotificationCenter.current().delegate = NotificationHandler.shared
        configureGoogleSignIn()
    }

    /// Google Sign-In powers the optional Google Calendar connection.
    private func configureGoogleSignIn() {
        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let plist = NSDictionary(contentsOfFile: path),
              let clientId = plist["CLIENT_ID"] as? String else {
            print("⚠️ GoogleService-Info.plist missing — Google Calendar disabled")
            return
        }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientId, serverClientID: clientId)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let error = initializationError {
                    errorView(error)
                } else if !amplifyConfigured {
                    loadingView
                        .task { await configureAmplify() }
                } else if !hasSeenWelcome {
                    WelcomeView()
                        .environmentObject(themeManager)
                        .transition(.opacity)
                        .onReceive(NotificationCenter.default.publisher(for: .welcomeCompleted)) { _ in
                            withAnimation(.easeInOut(duration: 0.5)) {
                                hasSeenWelcome = true
                            }
                        }
                } else {
                    ContentView()
                        .environmentObject(authManager)
                        .environmentObject(themeManager)
                        .task { await authManager.checkAuthenticationStatus() }
                }
            }
            .onOpenURL { url in
                GIDSignIn.sharedInstance.handle(url)
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Setting up MONU…")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.97, green: 0.96, blue: 0.94))
    }

    private func errorView(_ error: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 50))
                .foregroundColor(.red)
            Text("Initialization Failed")
                .font(.system(size: 20, weight: .bold))
            Text(error)
                .font(.system(size: 14))
                .foregroundColor(.red)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Button("Try Again") {
                initializationError = nil
                amplifyConfigured = false
            }
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.97, green: 0.96, blue: 0.94))
    }

    private func configureAmplify() async {
        guard !Self.hasConfiguredAmplify else {
            amplifyConfigured = true
            return
        }
        do {
            try Amplify.add(plugin: AWSCognitoAuthPlugin())
            try Amplify.add(plugin: AWSAPIPlugin())
            try Amplify.configure()
            Self.hasConfiguredAmplify = true
            amplifyConfigured = true
            await authManager.checkAuthenticationStatus()
        } catch {
            initializationError = """
            Amplify configuration failed: \(error.localizedDescription)

            Ensure amplifyconfiguration.json is bundled with the app.
            """
        }
    }
}

// MARK: - Notification Handler

final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationHandler()

    private override init() {
        super.init()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }
}
