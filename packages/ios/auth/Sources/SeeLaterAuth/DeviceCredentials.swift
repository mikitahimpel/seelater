import Foundation
import SeeLaterAPI
import SeeLaterPlatform

public struct DeviceCredentials: Codable, Sendable, Hashable {
    public let deviceID: DeviceID
    public let tokenID: ApiTokenID
    public let token: String

    public init(deviceID: DeviceID, tokenID: ApiTokenID, token: String) {
        self.deviceID = deviceID
        self.tokenID = tokenID
        self.token = token
    }
}

public struct CredentialStore: Sendable {
    static let account = "device-credentials"

    let secrets: any SecretStore

    public init(secrets: any SecretStore) {
        self.secrets = secrets
    }

    public func load() -> DeviceCredentials? {
        guard let data = try? secrets.read(Self.account) else {
            return nil
        }
        return try? JSONDecoder().decode(DeviceCredentials.self, from: data)
    }

    public func save(_ credentials: DeviceCredentials) throws(KeychainError) {
        let data = (try? JSONEncoder().encode(credentials)) ?? Data()
        try secrets.write(data, for: Self.account)
    }

    public func clear() {
        try? secrets.delete(Self.account)
    }
}
