import Foundation
import SeeLaterAPI
import SeeLaterPlatform

public actor SampleDevicesService: DevicesService {
    public struct Opened: Sendable, Equatable {
        public let url: Url
        public let space: Space?
        public let device: DeviceID
    }

    private let all: [Device]
    private var failure: LinksFailure?
    public private(set) var opened: [Opened] = []

    public init(devices: [Device] = SampleDevicesService.devices) {
        self.all = devices
    }

    public func fail(with failure: LinksFailure?) {
        self.failure = failure
    }

    public func devices() async throws(LinksFailure) -> [Device] {
        await NetworkDelay.wait()
        if let failure {
            throw failure
        }
        return all
    }

    public func open(_ url: Url, space: Space?, on device: DeviceID) async throws(LinksFailure) {
        if let failure {
            throw failure
        }
        guard let target = all.first(where: { $0.id == device }) else {
            throw .notFound
        }
        guard CommandTargets.takesCommands(target) else {
            let message = "\(target.name) is view only, so SeeLater changes nothing in its browser."
            throw .refused(message)
        }
        opened.append(Opened(url: url, space: space, device: device))
    }
}

extension SampleDevicesService {
    public static let laptopID = DeviceID("device-laptop")
    public static let phoneID = DeviceID("device-phone")
    public static let homeID = DeviceID("device-home")

    public static let devices: [Device] = [
        Device(
            id: laptopID,
            name: "Work laptop",
            kind: .zen,
            mode: .control,
            createdAt: SampleLinksService.now.addingTimeInterval(-30 * 86_400)
        ),
        Device(
            id: homeID,
            name: "Home desktop",
            kind: .zen,
            mode: .view,
            createdAt: SampleLinksService.now.addingTimeInterval(-60 * 86_400)
        ),
        Device(
            id: phoneID,
            name: "iPhone",
            kind: .ios,
            mode: .view,
            createdAt: SampleLinksService.now.addingTimeInterval(-10 * 86_400)
        ),
    ]
}
