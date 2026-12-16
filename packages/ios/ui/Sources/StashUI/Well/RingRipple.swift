import SwiftUI

public struct RingRipple: View {
    private static let rippleTime: TimeInterval = 0.7
    private static let momentum: Double = 0.12

    let seed: String
    let steps: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turn: Double = 0
    @State private var lastAngle: Double?
    @State private var glow: Double = 0.6
    @State private var rippleStart: Date?
    @State private var taps = 0
    @State private var ticks = 0

    public init(seed: String = "SeeLater", steps: Int = 6) {
        self.seed = seed
        self.steps = steps
    }

    public var body: some View {
        GeometryReader { geometry in
            TimelineView(.animation(paused: rippleStart == nil)) { timeline in
                WellCanvas(
                    seed: seed,
                    steps: steps,
                    pose: WellPose(turn: turn, glow: glow, ripple: ripple(at: timeline.date))
                )
            }
            .contentShape(.rect)
            .gesture(dial(in: geometry.size))
            .simultaneousGesture(SpatialTapGesture().onEnded { _ in tap() })
        }
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .sensoryFeedback(.selection, trigger: ticks)
        .accessibilityElement()
        .accessibilityLabel("Well")
        .accessibilityHint("Tap to send a ripple, drag to turn it.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            tap()
        }
    }

    private func ripple(at date: Date) -> Double? {
        guard let rippleStart, !reduceMotion else {
            return nil
        }
        let progress = date.timeIntervalSince(rippleStart) / Self.rippleTime
        return progress < 1 ? progress : nil
    }

    private func tap() {
        taps += 1
        rippleStart = Date()
        withAnimation(.easeOut(duration: 0.12)) {
            glow = 1
        }
        withAnimation(.easeOut(duration: 0.6).delay(0.12)) {
            glow = 0.6
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.rippleTime))
            rippleStart = nil
        }
    }

    private func dial(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                let middle = CGPoint(x: size.width / 2, y: size.height / 2)
                let angle = Self.degrees(of: value.location, around: middle)
                guard let last = lastAngle else {
                    lastAngle = angle
                    return
                }
                turn += Self.unwrapped(angle - last)
                lastAngle = angle
                let tick = Int((turn / WellDrawing.turnPerStep).rounded(.down))
                if tick != ticks {
                    ticks = tick
                }
            }
            .onEnded { value in
                lastAngle = nil
                guard !reduceMotion else {
                    return
                }
                let flick = value.predictedEndTranslation.width - value.translation.width
                withAnimation(.spring(duration: 0.6, bounce: 0)) {
                    turn += flick * Self.momentum
                }
            }
    }

    private static func degrees(of point: CGPoint, around middle: CGPoint) -> Double {
        atan2(point.y - middle.y, point.x - middle.x) * 180 / .pi
    }

    private static func unwrapped(_ sweep: Double) -> Double {
        var result = sweep
        while result > 180 {
            result -= 360
        }
        while result < -180 {
            result += 360
        }
        return result
    }
}

#Preview("Ring ripple") {
    RingRipple()
        .frame(width: 260, height: 260)
        .clipShape(.rect(cornerRadius: 58, style: .continuous))
}
