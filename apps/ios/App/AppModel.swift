import Foundation
import Observation
import SeeLaterAPI
import SeeLaterAuth
import SeeLaterCapture
import SeeLaterPlatform

@MainActor
@Observable
final class AppModel {
    let configuration: AppConfiguration
    let account: AccountModel
    @ObservationIgnored private let capture: CaptureWiring
    private(set) var waitingUploads = 0
    private(set) var session: SignedInSession?

    init(capture: CaptureWiring) {
        let configuration = capture.configuration
        let flow = SignInFlow(
            apiBaseURL: configuration.apiBaseURL,
            relyingPartyID: configuration.relyingPartyID,
            credentials: capture.credentials
        )
        let googleFlow = GoogleSignInFlow(
            apiBaseURL: configuration.apiBaseURL,
            credentials: capture.credentials
        )
        self.configuration = configuration
        self.capture = capture
        self.account = AccountModel(
            flow: flow,
            googleFlow: googleFlow,
            store: capture.credentials,
            apiBaseURL: configuration.apiBaseURL
        )
        updateSession()
    }

    static func make() -> Result<AppModel, any Error> {
        AppServices.wiring.map { AppModel(capture: $0) }
    }

    func refresh() async {
        updateSession()
        await account.verify()
        updateSession()
        await capture.uploader.flush()
        waitingUploads = capture.service.waitingCount()
    }

    private func updateSession() {
        let tokenID = account.credentials?.tokenID
        guard tokenID != session?.tokenID else {
            return
        }
        guard let tokenID else {
            session = nil
            ResponseCache.clearAll(folder: SignedInSession.cacheFolder)
            Task { await AppServices.today.clear() }
            return
        }
        let credentials = capture.credentials
        session = SignedInSession.live(
            tokenID: tokenID,
            apiBaseURL: configuration.apiBaseURL,
            token: { credentials.load()?.token },
            todayWiring: AppServices.today,
            saver: capture.service,
            onUnauthorized: { [weak self] in
                await self?.signOutIfRevoked()
            }
        )
    }

    private func signOutIfRevoked() async {
        await account.verify()
        updateSession()
    }
}
