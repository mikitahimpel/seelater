import SwiftUI

/// Opens Account, which the app shows as a sheet rather than a tab. The app sets it on its tabs;
/// a screen without it (a preview, the share sheet) shows no Account button.
public struct ShowAccountAction {
    private let action: @MainActor () -> Void

    public init(_ action: @escaping @MainActor () -> Void) {
        self.action = action
    }

    @MainActor public func callAsFunction() {
        action()
    }
}

extension EnvironmentValues {
    @Entry public var showAccount: ShowAccountAction?
}

/// The person button at the top right of Today and the Inbox, which opens Account.
public struct AccountButton: View {
    let action: ShowAccountAction

    public init(action: ShowAccountAction) {
        self.action = action
    }

    public var body: some View {
        Button {
            action()
        } label: {
            // A plain person: the glass button is already the circle.
            Label("Account", systemImage: "person")
        }
        .accessibilityIdentifier("account-button")
    }
}

extension View {
    /// Adds the Account button to the navigation bar when the app has set `showAccount`.
    public func accountToolbarButton(_ action: ShowAccountAction?) -> some View {
        toolbar {
            if let action {
                ToolbarItem(placement: .topBarTrailingIfAvailable) {
                    AccountButton(action: action)
                }
            }
        }
    }
}

extension ToolbarItemPlacement {
    /// `topBarTrailing` on iOS; the primary action on the macOS host, where `swift test` builds.
    static var topBarTrailingIfAvailable: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}
