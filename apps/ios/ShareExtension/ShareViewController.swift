import Observation
import SeeLaterCapture
import SeeLaterCrashReporting
import SeeLaterPlatform
import SwiftUI
import UIKit

final class ShareViewController: UIViewController {
    private static let closeDelay = Duration.seconds(1.2)

    private let state = ShareState()
    private var finished = false

    override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
        CrashReporting.start(.share)
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
    }

    required init?(coder: NSCoder) {
        CrashReporting.start(.share)
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let root = ShareRoot(state: state) { [weak self] in
            self?.finish()
        }
        let host = UIHostingController(rootView: root)
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        Task { await save() }
    }

    private func save() async {
        let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
        guard let link = await SharedItemReader.firstLink(in: items) else {
            state.phase = .failed("There is no web link in what you shared.")
            return
        }
        do {
            let wiring = try ShareServices.wiring.get()
            let receipt = try await wiring.service.save(url: link.url, title: link.title)
            state.phase = .saved(receipt)
        } catch let error as CaptureError {
            state.phase = .failed(error.localizedDescription)
            return
        } catch {
            state.phase = .failed("This build of SeeLater is missing its setup.")
            return
        }
        try? await Task.sleep(for: Self.closeDelay)
        finish()
    }

    private func finish() {
        guard !finished else {
            return
        }
        finished = true
        extensionContext?.completeRequest(returningItems: nil)
    }
}

@MainActor
enum ShareServices {
    static let wiring: Result<CaptureWiring, any Error> = Result { try CaptureWiring.make() }
}

@MainActor
@Observable
final class ShareState {
    var phase: SharePhase = .saving
}

struct ShareRoot: View {
    let state: ShareState
    let done: () -> Void

    var body: some View {
        ShareView(phase: state.phase, done: done)
    }
}
