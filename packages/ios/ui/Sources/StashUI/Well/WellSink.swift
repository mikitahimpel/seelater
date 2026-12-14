import SwiftUI

/// Done and archive: the view shrinks and twists down into the well one step at a time, each
/// step 7° more, with a light tick per step; at the bottom a core flashes once with a soft
/// success. Setting `isPresented` back to true plays it in reverse, for Undo.
///
/// The view stays in the hierarchy; remove it from your data in `onSunk`, when it is out of
/// sight. With Reduce Motion it fades instead.
struct WellSink: ViewModifier {
    /// How many steps down the well a sinking view takes.
    static let steps = 4
    /// The time each step takes: four steps and the flash stay near 400 ms.
    private static let stepTime: Duration = .milliseconds(75)
    /// What each step keeps of the view's size.
    private static let stepScale = 0.78

    let isPresented: Bool
    let onSunk: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var depth = 0
    @State private var flash = 0.0
    @State private var finished = 0
    @State private var run: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .scaleEffect(reduceMotion ? 1 : pow(Self.stepScale, Double(depth)))
            .rotationEffect(.degrees(reduceMotion ? 0 : WellDrawing.turnPerStep * Double(depth)))
            .opacity(opacity)
            .overlay {
                SinkCore(brightness: flash)
                    .allowsHitTesting(false)
            }
            .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: depth) { old, new in
                !reduceMotion && new > old
            }
            .sensoryFeedback(.success, trigger: finished)
            .onAppear {
                // A view that arrives already sunk (a row coming back with Undo) waits at the
                // bottom, to rise when `isPresented` turns true.
                if !isPresented {
                    depth = Self.steps
                }
            }
            .onChange(of: isPresented) { _, presented in
                play(presented)
            }
    }

    private var opacity: Double {
        if reduceMotion {
            return depth == 0 ? 1 : 0
        }
        // Readable for the first steps, then gone into the dark.
        return max(0, 1 - Double(depth) / Double(Self.steps)) * (depth == Self.steps ? 0 : 1)
    }

    private func play(_ presented: Bool) {
        run?.cancel()
        run = Task { @MainActor in
            if presented {
                await rise()
            } else {
                await sink()
            }
        }
    }

    private func sink() async {
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) {
                depth = Self.steps
            }
            try? await Task.sleep(for: .milliseconds(200))
            finish()
            return
        }
        while depth < Self.steps {
            withAnimation(.spring(duration: 0.14, bounce: 0)) {
                depth += 1
            }
            try? await Task.sleep(for: Self.stepTime)
            if Task.isCancelled {
                return
            }
        }
        withAnimation(.easeOut(duration: 0.08)) {
            flash = 1
        }
        try? await Task.sleep(for: .milliseconds(80))
        withAnimation(.easeOut(duration: 0.2)) {
            flash = 0
        }
        finish()
    }

    private func rise() async {
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) {
                depth = 0
            }
            return
        }
        while depth > 0 {
            withAnimation(.spring(duration: 0.14, bounce: 0)) {
                depth -= 1
            }
            try? await Task.sleep(for: Self.stepTime)
            if Task.isCancelled {
                return
            }
        }
    }

    private func finish() {
        guard !Task.isCancelled else {
            return
        }
        finished += 1
        onSunk()
    }
}

/// The light at the bottom of the well that a sinking view leaves behind for a moment.
private struct SinkCore: View {
    let brightness: Double

    var body: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(
                RadialGradient(
                    colors: [WellPalette.coreLight.color, WellPalette.copper.color],
                    center: .center,
                    startRadius: 0,
                    endRadius: 12
                )
            )
            .frame(width: 18, height: 18)
            .rotationEffect(.degrees(WellDrawing.turnPerStep * Double(WellSink.steps)))
            .scaleEffect(0.6 + 0.4 * brightness)
            .opacity(brightness)
            .accessibilityHidden(true)
    }
}

/// The same motion as a transition, for a view that is inserted and removed (a card in a
/// stack): it leaves down the well and comes back up out of it. Without per-step haptics; use
/// `.sinkIntoWell(isPresented:onSunk:)` for a view that stays while it sinks.
public struct WellSinkTransition: Transition {
    public init() {}

    public func body(content: Content, phase: TransitionPhase) -> some View {
        let depth = phase.isIdentity ? 0.0 : Double(WellSink.steps)
        content
            .scaleEffect(pow(0.78, depth))
            .rotationEffect(.degrees(WellDrawing.turnPerStep * depth))
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

public extension Transition where Self == WellSinkTransition {
    /// Into the well and back out of it.
    static var sinkIntoWell: WellSinkTransition { WellSinkTransition() }
}

public extension View {
    /// Sinks this view into the well when `isPresented` turns false and calls `onSunk` once it
    /// is out of sight; brings it back up when `isPresented` turns true again.
    func sinkIntoWell(isPresented: Bool, onSunk: @escaping () -> Void = {}) -> some View {
        modifier(WellSink(isPresented: isPresented, onSunk: onSunk))
    }
}
