import Observation
import SwiftUI

@MainActor
@Observable
public final class TabBarVisibility {
    public private(set) var isHidden = false

    public init() {}

    func set(hidden: Bool) {
        if isHidden != hidden {
            isHidden = hidden
        }
    }
}

extension EnvironmentValues {
    @Entry public var tabBarVisibility: TabBarVisibility?
    @Entry public var tabBarClearance: CGFloat = 0
}

extension View {
    public func hidesTabBar(whilePushed isPushed: Bool) -> some View {
        modifier(TabBarReport(isPushed: isPushed))
    }

    public func tabBarFollows(_ visibility: TabBarVisibility) -> some View {
        modifier(TabBarFollow(visibility: visibility))
    }
}

private struct TabBarReport: ViewModifier {
    let isPushed: Bool
    @Environment(\.tabBarVisibility) private var visibility

    func body(content: Content) -> some View {
        content
            .onChange(of: isPushed, initial: true) { _, pushed in
                visibility?.set(hidden: pushed)
            }
    }
}

private struct TabBarFollow: ViewModifier {
    let visibility: TabBarVisibility

    func body(content: Content) -> some View {
        content
            .environment(\.tabBarVisibility, visibility)
            #if os(iOS)
            .toolbarVisibility(.hidden, for: .tabBar)
            #endif
    }
}
