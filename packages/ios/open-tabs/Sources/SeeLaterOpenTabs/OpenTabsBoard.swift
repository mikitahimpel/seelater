import Foundation
import SeeLaterAPI

public struct TabRow: Identifiable, Sendable, Hashable {
    public let id: String
    public let deviceID: DeviceID
    public let tab: OpenTab
    public let savedLinkID: LinkID?
    public let silent: Bool
    public let closesOnDone: Bool

    public var isSaved: Bool {
        savedLinkID != nil
    }
}

public struct TabSection: Identifiable, Sendable, Hashable {
    public var id: DeviceID { device.id }
    public let device: Device
    public let rows: [TabRow]
    public let silent: Bool
    public let lastSeenAt: Date?
    public let closesOnDone: Bool
}

public struct OpenTabsBoard: Sendable, Equatable {
    struct Hidden: Sendable, Equatable {
        let deviceID: DeviceID
        let url: Url
        let since: Date
    }

    public private(set) var devices: [DeviceTabs] = []
    public private(set) var isLoaded = false
    private(set) var hidden: [Hidden] = []

    public init() {}

    public mutating func replace(with all: AllTabs) {
        devices = all.devices
        isLoaded = true
        dropRevealed()
    }

    public mutating func apply(_ update: TabsUpdated) {
        let index = devices.firstIndex { $0.device.id == update.device.id }
        if let index, let held = devices[index].snapshot, held.takenAt > update.snapshot.takenAt {
            return
        }
        let fresh = DeviceTabs(
            device: update.device,
            snapshot: update.snapshot,
            saved: update.saved,
            lastSeenAt: update.at,
            silent: false
        )
        if let index {
            devices[index] = fresh
        } else {
            devices.append(fresh)
        }
        dropRevealed()
    }

    public mutating func apply(_ update: DeviceUpdated) {
        guard let index = devices.firstIndex(where: { $0.device.id == update.device.id }) else {
            return
        }
        devices[index].device = update.device
    }

    public mutating func hide(_ row: TabRow, since: Date) {
        hidden.append(Hidden(deviceID: row.deviceID, url: row.tab.url, since: since))
    }

    public mutating func reveal(_ row: TabRow) {
        hidden.removeAll { $0.deviceID == row.deviceID && $0.url == row.tab.url }
    }

    public mutating func markSaved(_ row: TabRow, as linkID: LinkID) {
        guard let index = devices.firstIndex(where: { $0.device.id == row.deviceID }) else {
            return
        }
        var saved = devices[index].saved ?? []
        saved.append(SavedTab(url: row.tab.url, linkId: linkID))
        devices[index].saved = saved
    }

    public var sections: [TabSection] {
        let reporting = devices.filter { $0.snapshot != nil }
        let current = reporting.filter { $0.silent != true }
        let silent = reporting.filter { $0.silent == true }
        let ordered = current + silent
        return ordered.map(section)
    }

    private func section(_ entry: DeviceTabs) -> TabSection {
        let silent = entry.silent == true
        let closesOnDone = Self.closesOnDone(entry.device)
        let savedByURL = Dictionary(
            (entry.saved ?? []).map { ($0.url, $0.linkId) },
            uniquingKeysWith: { first, _ in first }
        )
        var seen: [Url: Int] = [:]
        var rows: [TabRow] = []
        for tab in entry.snapshot?.tabs ?? [] {
            let copy = seen[tab.url, default: 0]
            seen[tab.url] = copy + 1
            guard !isHidden(tab.url, on: entry.device.id) else {
                continue
            }
            rows.append(
                TabRow(
                    id: "\(entry.device.id.rawValue) \(copy) \(tab.url)",
                    deviceID: entry.device.id,
                    tab: tab,
                    savedLinkID: savedByURL[tab.url],
                    silent: silent,
                    closesOnDone: closesOnDone
                )
            )
        }
        return TabSection(
            device: entry.device,
            rows: rows,
            silent: silent,
            lastSeenAt: entry.lastSeenAt,
            closesOnDone: closesOnDone
        )
    }

    static func closesOnDone(_ device: Device) -> Bool {
        (device.kind == .zen || device.kind == .chromium) && device.mode == .control
    }

    private func isHidden(_ url: Url, on deviceID: DeviceID) -> Bool {
        hidden.contains { $0.deviceID == deviceID && $0.url == url }
    }

    private mutating func dropRevealed() {
        let reports = Dictionary(
            devices.compactMap { entry in entry.snapshot.map { (entry.device.id, $0.takenAt) } },
            uniquingKeysWith: { first, _ in first }
        )
        hidden.removeAll { entry in
            guard let takenAt = reports[entry.deviceID] else {
                return false
            }
            return takenAt > entry.since
        }
    }
}
