import Foundation
import SeeLaterPlatform
import SwiftUI

public enum LinkOpening: String, CaseIterable, Identifiable, Sendable {
    case inApp
    case safari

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

private struct BrowsedPage: Identifiable {
    let url: URL
    var id: URL { url }
}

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
    func linkBrowser() -> some View {
        modifier(LinkBrowser())
    }
}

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
