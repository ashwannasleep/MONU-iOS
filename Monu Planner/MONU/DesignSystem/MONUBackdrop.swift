import SwiftUI

/// The page behind every screen: plain paper, nothing moving.
struct MONUBackdrop: View {
    @Environment(\.monuTheme) private var theme

    var body: some View {
        theme.background
            .ignoresSafeArea()
    }
}

#Preview("MONU Backdrop") {
    MONUBackdrop()
        .environment(\.monuTheme, MONUTheme(isDark: false, accentName: .blue))
}
