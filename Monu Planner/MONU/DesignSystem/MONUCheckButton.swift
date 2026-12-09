import SwiftUI

struct MONUCheckButton: View {
    @Environment(\.monuTheme) private var theme
    let done: Bool
    var size: CGFloat = 26
    var color: Color?
    let onToggle: () -> Void

    var body: some View {
        let accent = color ?? theme.accentColor

        Button(action: onToggle) {
            ZStack {
                Circle()
                    .stroke(done ? accent : theme.lineStrong, lineWidth: 2)
                    .background(
                        Circle().fill(done ? accent : .clear)
                    )

                MONUIcon(.check, size: size * 0.62, stroke: 2.4)
                    .foregroundStyle(theme.accentInk)
                    .scaleEffect(done ? 1 : 0.3)
                    .opacity(done ? 1 : 0)
            }
            .frame(width: size, height: size)
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: done)
        }
        .buttonStyle(.monuPress)
        .sensoryFeedback(done ? .impact(flexibility: .soft, intensity: 0.8) : .impact(flexibility: .soft, intensity: 0.4), trigger: done)
    }
}

#Preview("MONU Check Button") {
    struct PreviewWrapper: View {
        @State private var done = false
        var body: some View {
            MONUCheckButton(done: done) { done.toggle() }
                .padding()
                .environment(\.monuTheme, MONUTheme(isDark: false, accentName: .blue))
        }
    }
    return PreviewWrapper()
}
