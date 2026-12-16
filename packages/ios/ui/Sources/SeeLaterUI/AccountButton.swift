import SwiftUI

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

public struct AccountButton: View {
    let action: ShowAccountAction

    public init(action: ShowAccountAction) {
        self.action = action
    }

    public var body: some View {
        Button {
            action()
        } label: {
            Label("Account", systemImage: "person")
        }
        .accessibilityIdentifier("account-button")
    }
}

extension View {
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
    static var topBarTrailingIfAvailable: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}
