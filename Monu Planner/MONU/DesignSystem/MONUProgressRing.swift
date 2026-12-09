import SwiftUI

struct MONUProgressRing<Center: View>: View {
    let value: Double
    var size: CGFloat = 44
    var stroke: CGFloat = 4
    var color: Color
    var track: Color
    var glow: Bool = false
    @ViewBuilder var center: () -> Center

    init(
        value: Double,
        size: CGFloat = 44,
        stroke: CGFloat = 4,
        color: Color,
        track: Color,
        glow: Bool = false,
        @ViewBuilder center: @escaping () -> Center = { EmptyView() }
    ) {
        self.value = min(max(value, 0), 1)
        self.size = size
        self.stroke = stroke
        self.color = color
        self.track = track
        self.glow = glow
        self.center = center
    }

    @State private var shown: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, lineWidth: stroke)

            Circle()
                .trim(from: 0, to: shown)
                .stroke(color, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: glow ? color.opacity(0.55) : .clear, radius: stroke * 1.3)

            center()
        }
        .frame(width: size, height: size)
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(0.1)) {
                shown = value
            }
        }
        .onChange(of: value) { _, newValue in
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                shown = newValue
            }
        }
    }
}

#Preview("MONU Progress Ring") {
    MONUProgressRing(
        value: 0.65,
        size: 64,
        stroke: 6,
        color: Color(hex: 0x54628E),
        track: Color.black.opacity(0.07)
    ) {
        Text("65")
            .font(.system(size: 22, weight: .semibold, design: .serif))
    }
    .padding()
}
