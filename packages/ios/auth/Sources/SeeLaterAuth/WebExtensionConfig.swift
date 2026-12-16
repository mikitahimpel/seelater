import Foundation
import SeeLaterPlatform

public enum WebExtensionConfig {
    public static let requestType = "stash/config"

    public static func answer(
        to message: Any?,
        credentials: DeviceCredentials?,
        configuration: AppConfiguration
    ) -> [String: String] {
        let type = (message as? [String: Any])?["type"] as? String
        guard type == requestType else {
            return ["state": "unknown-message"]
        }
        guard let credentials else {
            return signedOut
        }
        return [
            "state": "signed-in",
            "apiBaseUrl": configuration.apiBaseURL.absoluteString,
            "deviceToken": credentials.token,
        ]
    }

    public static let signedOut = ["state": "signed-out"]
}
