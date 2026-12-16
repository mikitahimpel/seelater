import Foundation

public struct AppConfiguration: Sendable, Equatable {
    public let host: String
    public let appGroupID: String
    public let keychainAccessGroup: String

    public enum Key {
        public static let host = "SeeLaterHost"
        public static let appGroup = "SeeLaterAppGroup"
        public static let keychainGroup = "SeeLaterKeychainGroup"
    }

    public init(host: String, appGroupID: String, keychainAccessGroup: String) {
        self.host = host
        self.appGroupID = appGroupID
        self.keychainAccessGroup = keychainAccessGroup
    }

    public init(info: [String: Any]) throws(AppConfigurationError) {
        let host = try Self.value(Key.host, in: info)
        guard URL(string: "https://\(host)")?.host() == host else {
            throw .invalid(Key.host, host)
        }
        self.host = host
        self.appGroupID = try Self.value(Key.appGroup, in: info)
        self.keychainAccessGroup = try Self.value(Key.keychainGroup, in: info)
    }

    public static func fromMainBundle() throws(AppConfigurationError) -> AppConfiguration {
        try AppConfiguration(info: Bundle.main.infoDictionary ?? [:])
    }

    public var webURL: URL {
        URL(string: "https://\(host)")!
    }

    public var apiBaseURL: URL {
        webURL.appending(path: "api")
    }

    public var mcpURL: URL {
        webURL.appending(path: "mcp")
    }

    public var relyingPartyID: String {
        host
    }

    private static func value(_ key: String, in info: [String: Any]) throws(AppConfigurationError)
        -> String
    {
        guard let value = info[key] as? String else {
            throw .missing(key)
        }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("$(") else {
            throw .invalid(key, value)
        }
        return trimmed
    }
}

public enum AppConfigurationError: Error, Equatable, Sendable {
    case missing(String)
    case invalid(String, String)
}
