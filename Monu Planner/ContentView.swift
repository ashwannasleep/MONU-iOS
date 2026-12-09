import SwiftUI

/// Entry gate: the sign-in page when signed out, otherwise straight into
/// the MONU tabs.
struct ContentView: View {
    @EnvironmentObject var authManager: AuthenticationManager

    @State private var hasEntered = false
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("selectedThemeColor") private var accentRaw = MONUAccentName.blue.rawValue

    private var landingTheme: MONUTheme {
        MONUTheme(isDark: isDarkMode, accentName: MONUAccentName(rawValue: accentRaw) ?? .blue)
    }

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
                    .transition(.opacity)
            } else {
                LandingPageView {
                    withAnimation(.easeInOut(duration: 0.4)) {
                        hasEntered = true
                    }
                }
                .environment(\.monuTheme, landingTheme)
                .preferredColorScheme(isDarkMode ? .dark : .light)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: hasEntered)
    }
}
