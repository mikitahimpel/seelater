import Foundation
import Observation
import StashAPI

/// Who is signed in and where: what Account shows about the person.
public struct AccountProfile: Sendable, Equatable {
    /// The name the person goes by; `nil` when the api could not say.
    public var name: String?
    /// Every device of the person: this iPhone, Macs and browsers.
    public var devices: [Device]

    public init(name: String?, devices: [Device]) {
        self.name = name
        self.devices = devices
    }

    /// The letters of the avatar: the first of the first and of the last word of the name.
    public var initials: String? {
        let words = (name ?? "").split(whereSeparator: \.isWhitespace)
        let letters = [words.first, words.count > 1 ? words.last : nil]
            .compactMap { $0?.first }
        return letters.isEmpty ? nil : String(letters).uppercased()
    }
}

extension Device {
    /// An SF Symbol for the kind of device.
    public var accountSymbol: String {
        switch kind {
        case .ios:
            "iphone"
        case .macAgent:
            "laptopcomputer"
        case .zen:
            "globe"
        }
    }

    /// What the device is, as a short line under its name.
    public func accountDetail(isThisDevice: Bool) -> String {
        if isThisDevice {
            return "This iPhone"
        }
        switch kind {
        case .ios:
            return "iPhone"
        case .macAgent:
            return "Mac"
        case .zen:
            return mode == .view ? "Browser · view only" : "Browser"
        }
    }
}

/// Where Account gets its profile: `StashAccountProfileLoader` from the api, a sample in the demo.
public protocol AccountProfileLoading: Sendable {
    /// `nil` when nothing could be loaded (offline).
    func load() async -> AccountProfile?
}

/// The profile over the generated client: `GET /members/me` and `GET /devices`.
public struct StashAccountProfileLoader: AccountProfileLoading {
    let client: StashClient

    public init(client: StashClient) {
        self.client = client
    }

    public func load() async -> AccountProfile? {
        async let account = try? await client.members.me()
        async let devices = try? await client.devices.list()
        let (name, list) = await (account?.displayName, devices)
        guard name != nil || list != nil else {
            return nil
        }
        return AccountProfile(name: name, devices: list ?? [])
    }
}

/// An invented profile, for previews and the demo launch.
public struct SampleAccountProfileLoader: AccountProfileLoading {
    public static let profile = AccountProfile(
        name: "Alex Example",
        devices: [
            Device(
                id: DeviceID("device-phone"), name: "iPhone", kind: .ios, mode: .view,
                createdAt: Date(timeIntervalSince1970: 1_750_000_000)
            ),
            Device(
                id: DeviceID("device-mac"), name: "Work MacBook", kind: .macAgent, mode: .view,
                createdAt: Date(timeIntervalSince1970: 1_740_000_000)
            ),
            Device(
                id: DeviceID("device-laptop"), name: "Zen on the laptop", kind: .zen,
                mode: .control, createdAt: Date(timeIntervalSince1970: 1_730_000_000)
            ),
        ]
    )

    private let result: AccountProfile?

    public init(_ profile: AccountProfile? = SampleAccountProfileLoader.profile) {
        self.result = profile
    }

    public func load() async -> AccountProfile? {
        result
    }
}

/// The profile Account shows, loaded when it opens and kept for the next time.
@MainActor
@Observable
public final class AccountProfileModel {
    public private(set) var profile: AccountProfile?

    @ObservationIgnored private let loader: any AccountProfileLoading

    public init(loader: any AccountProfileLoading) {
        self.loader = loader
    }

    /// Keeps what it had when the request fails.
    public func load() async {
        if let fresh = await loader.load() {
            profile = fresh
        }
    }
}
