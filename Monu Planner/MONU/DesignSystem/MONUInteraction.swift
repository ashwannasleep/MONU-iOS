import SwiftUI

/// Springy pressed state for anything tappable — cards, chips, rows.
struct MONUPressButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.965

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == MONUPressButtonStyle {
    static var monuPress: MONUPressButtonStyle { MONUPressButtonStyle() }
}
