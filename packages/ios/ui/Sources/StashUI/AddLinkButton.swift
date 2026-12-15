import SwiftUI

/// Opens the sheet that adds a link by hand. The app sets it on its tabs; a screen without it
/// (a preview) shows no "+".
public struct ShowAddLinkAction {
    private let action: @MainActor () -> Void

    public init(_ action: @escaping @MainActor () -> Void) {
        self.action = action
    }

    @MainActor public func callAsFunction() {
        action()
    }
}

extension EnvironmentValues {
    @Entry public var showAddLink: ShowAddLinkAction?
}

/// The "+" in the Inbox's header, a glass circle like its neighbours.
public struct AddLinkButton: View {
    let action: ShowAddLinkAction

    public init(action: ShowAddLinkAction) {
        self.action = action
    }

    @State private var taps = 0

    public var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Label("Add a link", systemImage: "plus")
        }
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .accessibilityIdentifier("add-link-button")
    }
}
