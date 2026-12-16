import Foundation
import SeeLaterAPI
import SeeLaterPlatform
import Testing
@testable import SeeLaterAuth

struct WebExtensionConfigTests {
    let configuration = AppConfiguration(
        host: "seelater.example.com",
        appGroupID: "group.link.seelater.ios",
        keychainAccessGroup: "TEAMID.link.seelater.ios.shared"
    )
    let credentials = DeviceCredentials(
        deviceID: DeviceID("device-1"),
        tokenID: ApiTokenID("token-1"),
        token: "synthetic-token"
    )
    let request: [String: Any] = ["type": "stash/config"]

    @Test func givesTheApiAndTheDeviceTokenWhenSignedIn() {
        let answer = WebExtensionConfig.answer(
            to: request,
            credentials: credentials,
            configuration: configuration
        )
        #expect(answer == [
            "state": "signed-in",
            "apiBaseUrl": "https://seelater.example.com/api",
            "deviceToken": "synthetic-token",
        ])
    }

    @Test func givesNothingWhenSignedOut() {
        let answer = WebExtensionConfig.answer(
            to: request,
            credentials: nil,
            configuration: configuration
        )
        #expect(answer == ["state": "signed-out"])
    }

    @Test func givesNoTokenForAnotherMessage() {
        let other: [String: Any] = ["type": "something-else"]
        for message: Any? in [other, "stash/config", nil] {
            let answer = WebExtensionConfig.answer(
                to: message,
                credentials: credentials,
                configuration: configuration
            )
            #expect(answer == ["state": "unknown-message"])
        }
    }
}
