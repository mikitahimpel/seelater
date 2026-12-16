import Foundation
import Observation
import StashPlatform

/// The "+" sheet: a field with a web address in it, and Save.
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

    /// The link the field stands for, `nil` until it holds a web address.
    public var link: URL? {
        LinkText.webURL(typed: text)
    }

    public var canSave: Bool {
        link != nil && phase != .saving
    }

    /// What the paste button handed over: the first link in it, else the text as it came.
    public func paste(_ pasted: String) {
        text = LinkText.firstWebURL(in: pasted)?.absoluteString ?? pasted
        phase = .editing
    }

    /// Saves the link. Answers whether it was kept; the sheet closes then.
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
