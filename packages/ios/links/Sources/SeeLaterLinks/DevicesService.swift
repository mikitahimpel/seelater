import Foundation
import SeeLaterAPI

public protocol DevicesService: Sendable {
    func devices() async throws(LinksFailure) -> [Device]
    func open(_ url: Url, space: Space?, on device: DeviceID) async throws(LinksFailure)
}

public enum CommandTargets {
    public static func takesCommands(_ device: Device) -> Bool {
        (device.kind == .zen || device.kind == .chromium) && device.mode == .control
    }

    public static func of(_ devices: [Device]) -> [Device] {
        devices
            .filter(takesCommands)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

public struct SeeLaterDevicesService: DevicesService {
    let client: SeeLaterClient

    public init(client: SeeLaterClient) {
        self.client = client
    }

    public func devices() async throws(LinksFailure) -> [Device] {
        do {
            return try await client.devices.list()
        } catch {
            throw LinksFailure(error)
        }
    }

    public func open(_ url: Url, space: Space?, on device: DeviceID) async throws(LinksFailure) {
        let command = CommandPayload.openUrlPayload(OpenUrlPayload(url: url, space: space))
        do {
            _ = try await client.devices.sendCommand(id: device, command)
        } catch {
            throw LinksFailure(error)
        }
    }
}
