import Foundation
import SeeLaterAuth
import SeeLaterCrashReporting
import SeeLaterPlatform

final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    override init() {
        CrashReporting.start(.safari)
        super.init()
    }

    func beginRequest(with context: NSExtensionContext) {
        let message = WebExtensionRequest.message(in: context)
        WebExtensionRequest.reply(Self.answer(to: message), to: context)
    }

    private static func answer(to message: Any?) -> [String: String] {
        guard let configuration = try? AppConfiguration.fromMainBundle() else {
            return WebExtensionConfig.signedOut
        }
        let keychain = KeychainStore(accessGroup: configuration.keychainAccessGroup)
        let credentials = CredentialStore(secrets: keychain).load()
        return WebExtensionConfig.answer(
            to: message,
            credentials: credentials,
            configuration: configuration
        )
    }
}
