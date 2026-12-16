import SwiftUI

struct WellRefresh: ViewModifier {
    private static let side: CGFloat = 34
    private static let detent: CGFloat = 14
    private static let detents = 6
    private static let spin: Double = 160

    let action: @Sendable () async -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pull: CGFloat = 0
    @State private var isPulling = false
    @State private var refreshStart: Date?
    @State private var dropInDate = Date()
    @State private var lit = 0

    func body(content: Content) -> some View {
        content
            .environment(\.wellDropInDate, dropInDate)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                -(geometry.contentOffset.y + geometry.contentInsets.top)
            } action: { _, newPull in
                pull = max(0, newPull)
            }
            .onScrollPhaseChange { _, phase in
                isPulling = phase == .interacting
            }
            .refreshable {
                await refresh()
            }
            .overlay(alignment: .top) {
                well
            }
            .sensoryFeedback(.selection, trigger: detent) { old, new in
                isPulling && new > old && !reduceMotion
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: lit)
    }

    private var detent: Int {
        min(Int(pull / Self.detent), Self.detents)
    }

    private var shows: Bool {
        pull > 4 || refreshStart != nil
    }

    private var well: some View {
        TimelineView(.animation(paused: refreshStart == nil || reduceMotion)) { timeline in
            let shape = RoundedRectangle(cornerRadius: Self.side * 0.3, style: .continuous)
            WellCanvas(seed: "refresh", steps: 4, pose: pose(at: timeline.date))
                .frame(width: Self.side, height: Self.side)
                .clipShape(shape)
                .coverRim(shape)
        }
        .scaleEffect(shows ? min(1, 0.6 + pull / 150) : 0.6)
        .opacity(shows ? min(1, pull / 40 + (refreshStart == nil ? 0 : 1)) : 0)
        .padding(.top, max(8, pull / 2 - Self.side / 2))
        .animation(.spring(duration: 0.3, bounce: 0), value: refreshStart == nil)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pose(at date: Date) -> WellPose {
        let wound = reduceMotion ? 0 : Double(detent) * WellDrawing.turnPerStep
        guard let refreshStart else {
            return WellPose(turn: wound, glow: Double(detent) / Double(Self.detents) * 0.6)
        }
        let spun = reduceMotion ? 0 : date.timeIntervalSince(refreshStart) * Self.spin
        return WellPose(turn: wound + spun, glow: 1)
    }

    private func refresh() async {
        refreshStart = Date()
        lit += 1
        await action()
        refreshStart = nil
        dropInDate = Date()
    }
}

struct WellDropIn: ViewModifier {
    private static let window: TimeInterval = 0.8
    private static let stagger: Double = 0.045
    private static let maxOrder = 8

    let order: Int

    @Environment(\.wellDropInDate) private var loadDate
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = true

    func body(content: Content) -> some View {
        content
            .opacity(landed ? 1 : 0)
            .offset(y: landed || reduceMotion ? 0 : 8)
            .onAppear {
                guard Date().timeIntervalSince(loadDate) < Self.window else {
                    return
                }
                landed = false
                let delay = Double(min(order, Self.maxOrder)) * Self.stagger
                withAnimation(.spring(duration: 0.35, bounce: 0).delay(delay)) {
                    landed = true
                }
            }
    }
}

extension EnvironmentValues {
    @Entry var wellDropInDate = Date.distantPast
}

public extension View {
    func wellRefresh(action: @escaping @Sendable () async -> Void) -> some View {
        modifier(WellRefresh(action: action))
    }

    func wellArrivals(at date: Date) -> some View {
        environment(\.wellDropInDate, date)
    }

    func wellDropIn(order: Int) -> some View {
        modifier(WellDropIn(order: order))
    }
}
