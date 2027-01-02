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
    /// The floating tab bar's height. A root screen keeps this much room under its content
    /// (`tabBarRoom()`); a pushed screen has none.
    @Entry public var tabBarRoom: CGFloat = 0
}

extension View {
    /// Takes the stack's path as a binding and reads it in its own modifier, so a push or pop
    /// re-renders only the modifier, not the root screen that owns the path.
    public func hidesTabBar(whilePushed path: Binding<NavigationPath>) -> some View {
        modifier(TabBarReport(path: path))
    }

    public func tabBarFollows(_ visibility: TabBarVisibility) -> some View {
        modifier(TabBarFollow(visibility: visibility))
    }

    /// Reserves the floating tab bar's room under a root screen. The bar floats over the whole
    /// tab view instead of taking its safe area, so hiding it while a screen is pushed changes no
    /// layout: the root keeps its room and slides away with it, and the pushed screen never had any.
    public func tabBarRoom() -> some View {
        modifier(TabBarRoom())
    }
}

private struct TabBarReport: ViewModifier {
    @Binding var path: NavigationPath
    @Environment(\.tabBarVisibility) private var visibility

    func body(content: Content) -> some View {
        content
            .onChange(of: path.isEmpty, initial: true) { _, isRoot in
                visibility?.set(hidden: !isRoot)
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

private struct TabBarRoom: ViewModifier {
    @Environment(\.tabBarRoom) private var room

    func body(content: Content) -> some View {
        content
            .safeAreaBar(edge: .bottom, spacing: 0) {
                Color.clear
                    .frame(height: room)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}
