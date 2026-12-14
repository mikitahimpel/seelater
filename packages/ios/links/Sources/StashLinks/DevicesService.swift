import Foundation
import StashAPI

/// The person's other devices, for "Open on …" and for where a link was saved from.
/// `StashDevicesService` is the live one; tests, previews and the demo launch use
/// `SampleDevicesService`.
public protocol DevicesService: Sendable {
    /// Every device of the person (`GET /devices`).
    func devices() async throws(LinksFailure) -> [Device]
    /// Asks `device` to open `url` in a new tab, in `space` when it has one
    /// (`POST /devices/:id/commands` with an `open-url` command).
    func open(_ url: Url, space: Space?, on device: DeviceID) async throws(LinksFailure)
}

/// Which devices can open a link sent from this iPhone.
public enum CommandTargets {
    /// Only a browser with the extension asks for commands (`zen`), and only in `control` mode
    /// may Stash act in it. The api refuses the rest (`Conflict`), so they are not offered.
    public static func takesCommands(_ device: Device) -> Bool {
        device.kind == .zen && device.mode == .control
    }

    /// The devices to offer, by name.
    public static func of(_ devices: [Device]) -> [Device] {
        devices
            .filter(takesCommands)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

/// `DevicesService` over the generated client.
public struct StashDevicesService: DevicesService {
    let client: StashClient

    public init(client: StashClient) {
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
