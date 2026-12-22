import Foundation
import Observation
import SeeLaterPlatform

@MainActor
@Observable
public final class AddLinkModel {
    public enum Phase: Equatable, Sendable {
        case editing
        case saving
        case saved(CaptureReceipt)
        case failed(String)
    }

    public var text = ""
    public private(set) var phase = Phase.editing
    public private(set) var preview: LinkPreview?

    @ObservationIgnored private let saver: any LinkSaving
    @ObservationIgnored private let previewer: any LinkPreviewing

    private static let typingPause: Duration = .milliseconds(450)

    public init(saver: any LinkSaving, previewer: any LinkPreviewing = SampleLinkPreviewer()) {
        self.saver = saver
        self.previewer = previewer
    }

    public func loadPreview(for url: URL?) async {
        guard let url else {
            preview = nil
            return
        }
        if preview?.url != url {
            preview = nil
        }
        guard (try? await Task.sleep(for: Self.typingPause)) != nil else {
            return
        }
        let loaded = await previewer.preview(for: url)
        guard !Task.isCancelled else {
            return
        }
        preview = loaded
    }

    public var link: URL? {
        LinkText.webURL(typed: text)
    }

    public var canSave: Bool {
        link != nil && phase != .saving
    }

    public func paste(_ pasted: String) {
        text = LinkText.firstWebURL(in: pasted)?.absoluteString ?? pasted
        phase = .editing
    }

    public func edited() {
        if case .failed = phase {
            phase = .editing
        }
    }

    @discardableResult
    public func save() async -> Bool {
        guard let link, phase != .saving else {
            return false
        }
        phase = .saving
        do {
            phase = .saved(try await saver.save(url: link, title: nil))
            return true
        } catch {
            phase = .failed(error.localizedDescription)
            return false
        }
    }
}
