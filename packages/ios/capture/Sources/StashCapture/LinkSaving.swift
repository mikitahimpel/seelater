import Foundation

/// Saves a link: the app's "+" sheet, the copied-link banner and the share sheet go through this.
/// `CaptureService` is the live one; tests and the demo launch use `SampleLinkSaver`.
public protocol LinkSaving: Sendable {
    func save(url: URL, title: String?) async throws(CaptureError) -> CaptureReceipt
}

extension CaptureService: LinkSaving {}

/// A saver that keeps what it was given, for tests, previews and the demo launch. `onSave`
/// lets the demo lay the new link over the Inbox, as the live stream does for a real one.
public actor SampleLinkSaver: LinkSaving {
    public private(set) var saved: [URL] = []
    private let onSave: @Sendable (URL) async -> Void
    private let result: Result<CaptureReceipt, CaptureError>

    public init(
        result: Result<CaptureReceipt, CaptureError> = .success(.uploading),
        onSave: @escaping @Sendable (URL) async -> Void = { _ in }
    ) {
        self.result = result
        self.onSave = onSave
    }

    public func save(url: URL, title: String?) async throws(CaptureError) -> CaptureReceipt {
        let receipt = try result.get()
        saved.append(url)
        await onSave(url)
        return receipt
    }
}
