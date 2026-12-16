import Observation
import SwiftUI

/// Whether the app's tab bar is out of the way because a stack has pushed a screen that has its
/// own bottom bar (a link's page). Each tab's stack reports its path here (`.hidesTabBar(...)`),
/// and the app applies the answer once, on the `TabView`. The path changes the moment a screen is
/// pushed or popped, so the bar leaves and returns with the navigation itself; a screen asking
/// for it from inside (`toolbarVisibility`) brings it back only after a pop has ended.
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
}

extension View {
    /// Hides the app's tab bar while `isPushed` is true: pass whether this stack's path holds a
    /// screen.
    public func hidesTabBar(whilePushed isPushed: Bool) -> some View {
        modifier(TabBarReport(isPushed: isPushed))
    }

    /// Applies what the stacks inside reported to the tab bar. Put it on the `TabView`.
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
            .toolbarVisibility(visibility.isHidden ? .hidden : .visible, for: .tabBar)
            #endif
    }
}
