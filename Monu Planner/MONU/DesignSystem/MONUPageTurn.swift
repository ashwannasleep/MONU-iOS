import SwiftUI

// MARK: - Page turn
//
// Turning a page in a bound planner: the sheet lifts at its outer edge and
// swings over the binding on the left. Forward, the current page turns away
// and the next one is already lying beneath it. Back, the previous page
// swings in on top and settles.

/// Which way the stack is turning. A reference, so a page that is already
/// on its way out still reads the direction of the turn that removed it.
private final class MONUPageDirection {
    var forward = true
}

private struct MONUPageTurnEffect: ViewModifier, Animatable {
    enum Role { case incoming, outgoing }

    /// 0 = settled, 1 = fully in or out.
    var progress: Double
    let role: Role
    let direction: MONUPageDirection

    // Evaluated every frame, so the page stays opaque until it is edge-on
    // instead of fading across the whole turn.
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    /// Forward, the outgoing page turns; back, the incoming one does. The
    /// other page just lies still underneath until the turn is done.
    private var turns: Bool {
        role == .outgoing ? direction.forward : !direction.forward
    }

    func body(content: Content) -> some View {
        let lift = turns ? progress : 0
        content
            // A lifted page catches a little less light.
            .brightness(-0.05 * lift)
            .rotation3DEffect(
                .degrees(-86 * lift),
                axis: (x: 0, y: 1, z: 0),
                anchor: .leading,
                perspective: 0.12
            )
            .opacity(lift > 0.97 ? 0 : 1)
    }
}

/// Where a page stack is and which way it last turned. Keep one per stack
/// in @State and change it only through `turn(_:forward:apply:)`.
struct MONUPageTurnState {
    fileprivate let direction = MONUPageDirection()
    /// The turning page must be drawn above the other one: forward the old
    /// page is on top, back the new page is.
    fileprivate(set) var depth: Double = 0

    /// Turn one page. `apply` changes what the stack shows.
    static func turn(_ state: Binding<MONUPageTurnState>, forward: Bool, apply: () -> Void) {
        state.wrappedValue.direction.forward = forward
        withAnimation(.easeInOut(duration: 0.48)) {
            state.wrappedValue.depth += forward ? -1 : 1
            apply()
        }
    }
}

/// Shows one page at a time, keyed by `key`, and turns between pages.
struct MONUPageStack<Key: Hashable, Page: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let key: Key
    let state: MONUPageTurnState
    @ViewBuilder let page: () -> Page

    var body: some View {
        ZStack {
            page()
                .id(key)
                .zIndex(state.depth)
                .transition(transition)
        }
    }

    private var transition: AnyTransition {
        if reduceMotion { return .opacity }
        let d = state.direction
        return .asymmetric(
            insertion: .modifier(
                active: MONUPageTurnEffect(progress: 1, role: .incoming, direction: d),
                identity: MONUPageTurnEffect(progress: 0, role: .incoming, direction: d)
            ),
            removal: .modifier(
                active: MONUPageTurnEffect(progress: 1, role: .outgoing, direction: d),
                identity: MONUPageTurnEffect(progress: 0, role: .outgoing, direction: d)
            )
        )
    }
}
