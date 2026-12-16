import Foundation
import SeeLaterAPI

public enum CaptureReceipt: Equatable, Sendable {
    case uploading
    case waitingForSignIn
}

public struct CaptureService: Sendable {
    let uploader: CaptureUploader
    let deviceID: @Sendable () -> DeviceID?

    public init(uploader: CaptureUploader, deviceID: @escaping @Sendable () -> DeviceID?) {
        self.uploader = uploader
        self.deviceID = deviceID
    }

    public func save(url: URL, title: String?) async throws(CaptureError) -> CaptureReceipt {
        let input = try CaptureLink.input(url: url, title: title, deviceID: deviceID())
        _ = try uploader.queue.enqueue(input)
        let result = await uploader.flush()
        return result == .waitingForSignIn ? .waitingForSignIn : .uploading
    }

    public func waitingCount() -> Int {
        uploader.queue.pending().count
    }
}
