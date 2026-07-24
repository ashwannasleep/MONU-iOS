import SwiftUI

/// Entry gate: the landing threshold (wordmark, quote, Start Planning —
/// or sign-in when logged out), then the MONU tab experience.
struct ContentView: View {
    @EnvironmentObject var authManager: AuthenticationManager
    @EnvironmentObject var themeManager: ThemeManager

    @State private var hasEntered = false

    private var isUIPreview: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-monuUIPreview")
        #else
        false
        #endif
    }

    var body: some View {
        ZStack {
            if (authManager.isAuthenticated && hasEntered) || isUIPreview {
                MONUMainView()
                    .transition(.blurReplace)
            } else {
                LandingPageView {
                    withAnimation(.easeInOut(duration: 0.6)) {
                        hasEntered = true
                    }
                }
                .transition(.blurReplace)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: hasEntered)
    }
}
