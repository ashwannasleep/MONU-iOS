import SwiftUI

struct MONUCard<Content: View>: View {
    @Environment(\.monuTheme) private var theme
    let padding: CGFloat
    var onTap: (() -> Void)?
    private let content: Content

    init(padding: CGFloat = 16, onTap: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.onTap = onTap
        self.content = content()
    }

    var body: some View {
        Group {
            if let onTap {
                Button(action: onTap) { cardBody }
                    .buttonStyle(.monuPress)
            } else {
                cardBody
            }
        }
    }

    private var cardBody: some View {
        // The VStack matters: without it a multi-view ViewBuilder would get
        // the card background applied to every child individually.
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(theme.line, lineWidth: 1)
            }
            .shadow(color: theme.cardShadow, radius: 5, x: 0, y: 2)
    }
}

#Preview("MONU Card") {
    MONUCard {
        Text("Card content")
    }
    .padding()
    .background(Color(hex: 0xF6F2E9))
    .environment(\.monuTheme, MONUTheme(isDark: false, accentName: .blue))
}
