import Foundation
import Observation
import SeeLaterAPI
import SeeLaterPlatform

public struct AccountProfile: Sendable, Equatable, Codable {
    public var name: String?
    public var devices: [Device]

    public init(name: String?, devices: [Device]) {
        self.name = name
        self.devices = devices
    }

    public var initials: String? {
        let words = (name ?? "").split(whereSeparator: \.isWhitespace)
        let letters = [words.first, words.count > 1 ? words.last : nil]
            .compactMap { $0?.first }
        return letters.isEmpty ? nil : String(letters).uppercased()
    }
}

extension Device {
    public var accountSymbol: String {
        switch kind {
        case .ios:
            "iphone"
        case .macAgent:
            "laptopcomputer"
        case .zen, .chromium:
            "globe"
        case .unknown:
            "questionmark.circle"
        }
    }

    public func accountDetail(isThisDevice: Bool) -> String {
        if isThisDevice {
            return "This iPhone"
        }
        switch kind {
        case .ios:
            return "iPhone"
        case .macAgent:
            return "Mac"
        case .zen, .chromium:
            return mode == .view ? "Browser · view only" : "Browser"
        case .unknown:
            return "Device"
        }
    }
}

public protocol AccountProfileLoading: Sendable {
    func load() async -> AccountProfile?
}

public struct SeeLaterAccountProfileLoader: AccountProfileLoading {
    let client: SeeLaterClient

    public init(client: SeeLaterClient) {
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
        await NetworkDelay.wait()
        return result
    }
}

@MainActor
@Observable
public final class AccountProfileModel {
    public private(set) var profile: AccountProfile?
    public private(set) var hasLoaded = false

    @ObservationIgnored private let loader: any AccountProfileLoading
    @ObservationIgnored private let cache: ResponseCache

    private static let cacheKey = "account-profile"

    public init(loader: any AccountProfileLoading, cache: ResponseCache = .none) {
        self.loader = loader
        self.cache = cache
        self.profile = cache.load(AccountProfile.self, named: Self.cacheKey)
    }

    public func load() async {
        defer { hasLoaded = true }
        if let fresh = await loader.load() {
            profile = fresh
            cache.save(fresh, named: Self.cacheKey)
        }
    }
}
