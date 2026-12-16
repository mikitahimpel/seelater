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

    @ObservationIgnored private let saver: any LinkSaving

    public init(saver: any LinkSaving) {
        self.saver = saver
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
