import Foundation

public protocol LinkSaving: Sendable {
    func save(url: URL, title: String?) async throws(CaptureError) -> CaptureReceipt
}

extension CaptureService: LinkSaving {}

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
