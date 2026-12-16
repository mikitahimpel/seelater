import SwiftUI

struct WellSink: ViewModifier {
    static let steps = 4
    private static let stepTime: Duration = .milliseconds(75)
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
    static var sinkIntoWell: WellSinkTransition { WellSinkTransition() }
}

public extension View {
    func sinkIntoWell(isPresented: Bool, onSunk: @escaping () -> Void = {}) -> some View {
        modifier(WellSink(isPresented: isPresented, onSunk: onSunk))
    }
}
