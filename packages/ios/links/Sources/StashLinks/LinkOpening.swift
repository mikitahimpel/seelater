import Foundation
import StashPlatform
import SwiftUI

/// Where a link opens: in SeeLater's in-app Safari, or in the Safari app. The person picks it in
/// the Inbox's menu; it is kept in the app's defaults.
public enum LinkOpening: String, CaseIterable, Identifiable, Sendable {
    case inApp
    case safari

    /// The defaults key of the choice.
    public static let storageKey = "open-links-in"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .inApp:
            "SeeLater"
        case .safari:
            "Safari"
        }
    }

    public var systemImage: String {
        switch self {
        case .inApp:
            "rectangle.portrait.on.rectangle.portrait"
        case .safari:
            "safari"
        }
    }
}

/// Opens a link the way the person chose (`LinkOpening`). The screens call it from the
/// environment; `linkBrowser()` provides it.
public struct OpenLinkAction: Sendable {
    let handler: @MainActor @Sendable (URL) -> Void

    @MainActor
    public func callAsFunction(_ url: URL) {
        handler(url)
    }
}

extension EnvironmentValues {
    @Entry var openLink = OpenLinkAction { _ in }
}

/// A page shown in the in-app browser.
private struct BrowsedPage: Identifiable {
    let url: URL
    var id: URL { url }
}

/// Provides `openLink` to the screens under it, and shows the in-app browser when the person
/// chose SeeLater. A page the in-app browser can't show (not `http`) goes to the system.
private struct LinkBrowser: ViewModifier {
    @AppStorage(LinkOpening.storageKey) private var opening = LinkOpening.inApp
    @Environment(\.openURL) private var openURL
    @State private var page: BrowsedPage?

    func body(content: Content) -> some View {
        content
            .environment(\.openLink, OpenLinkAction { url in open(url) })
            #if os(iOS)
            .fullScreenCover(item: $page) { page in
                SafariView(url: page.url) {
                    self.page = nil
                }
                .ignoresSafeArea()
            }
            #endif
    }

    private func open(_ url: URL) {
        #if os(iOS)
        if opening == .inApp, SafariPages.canOpen(url) {
            page = BrowsedPage(url: url)
            return
        }
        #endif
        openURL(url)
    }
}

extension View {
    /// Lets the screens under this view open links where the person chose (`LinkOpening`).
    func linkBrowser() -> some View {
        modifier(LinkBrowser())
    }
}

/// The choice of `LinkOpening`, as a picker for a menu or a form.
struct LinkOpeningPicker: View {
    @AppStorage(LinkOpening.storageKey) private var opening = LinkOpening.inApp

    var body: some View {
        Picker(selection: $opening) {
            ForEach(LinkOpening.allCases) { choice in
                Label(choice.title, systemImage: choice.systemImage)
                    .tag(choice)
            }
        } label: {
            Label("Open links in", systemImage: "arrow.up.forward.square")
        }
        .pickerStyle(.menu)
        .sensoryFeedback(.selection, trigger: opening)
        .accessibilityIdentifier("open-links-in")
    }
}

/// Account's section for where links open: the same choice as the Inbox's menu.
public struct LinkOpeningSection: View {
    public init() {}

    public var body: some View {
        Section {
            LinkOpeningPicker()
        } footer: {
            Text("Where a link opens when you tap it.")
        }
    }
}
