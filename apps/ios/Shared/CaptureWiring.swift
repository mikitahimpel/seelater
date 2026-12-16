import Foundation
import SeeLaterAPI
import SeeLaterAuth
import SeeLaterCapture
import SeeLaterPlatform

struct CaptureWiring: Sendable {
    static let queueFolder = "capture-queue"

    let configuration: AppConfiguration
    let credentials: CredentialStore
    let queue: CaptureQueue
    let uploader: CaptureUploader
    let service: CaptureService

    static var ownSessionIdentifier: String {
        "\(Bundle.main.bundleIdentifier ?? "link.seelater.ios").capture"
    }

    static func make() throws -> CaptureWiring {
        let configuration = try AppConfiguration.fromMainBundle()
        let keychain = KeychainStore(accessGroup: configuration.keychainAccessGroup)
        let credentials = CredentialStore(secrets: keychain)
        let directory = try SharedContainer.directory(
            appGroupID: configuration.appGroupID,
            named: queueFolder
        )
        let queue = CaptureQueue(directory: directory)
        let uploader = makeUploader(
            configuration: configuration,
            credentials: credentials,
            queue: queue,
            sessionIdentifier: ownSessionIdentifier
        )
        let service = CaptureService(uploader: uploader, deviceID: { credentials.load()?.deviceID })
        return CaptureWiring(
            configuration: configuration,
            credentials: credentials,
            queue: queue,
            uploader: uploader,
            service: service
        )
    }

    func uploader(sessionIdentifier: String) -> CaptureUploader {
        Self.makeUploader(
            configuration: configuration,
            credentials: credentials,
            queue: queue,
            sessionIdentifier: sessionIdentifier
        )
    }

    private static func makeUploader(
        configuration: AppConfiguration,
        credentials: CredentialStore,
        queue: CaptureQueue,
        sessionIdentifier: String
    ) -> CaptureUploader {
        CaptureUploader(
            queue: queue,
            apiBaseURL: configuration.apiBaseURL,
            appGroupID: configuration.appGroupID,
            sessionIdentifier: sessionIdentifier,
            token: { credentials.load()?.token }
        )
    }
}
