import AuthenticationServices
import Foundation

#if os(iOS)
    import UIKit
#endif

public enum WebAuthenticationError: Error, Equatable, Sendable {
    /// The person closed the sheet.
    case cancelled
    /// The sheet could not open, or ended without a callback URL.
    case failed(String)
}

/// Opens a sign-in page in a system web sheet and waits until the page sends the browser to a
/// URL of `callbackScheme`, which ends the sheet.
public protocol WebAuthenticating: Sendable {
    @MainActor
    func authenticate(url: URL, callbackScheme: String) async throws(WebAuthenticationError)
        -> URL
}

/// The system web sheet, `ASWebAuthenticationSession`. It shares Safari's cookies, so an account
/// already signed in there (Google) needs only a tap; the system first asks whether the app may
/// use the site to sign in. The callback scheme needs no entry in the Info.plist: the session
/// catches the URL itself, and no other app can receive it.
@MainActor
public final class SystemWebAuthenticator: NSObject, WebAuthenticating {
    /// The running session: it must stay alive until it calls back.
    private var session: ASWebAuthenticationSession?

    override public init() {
        super.init()
    }

    public func authenticate(url: URL, callbackScheme: String) async throws(WebAuthenticationError)
        -> URL
    {
        let result: Result<URL, WebAuthenticationError> = await withCheckedContinuation {
            continuation in
            let session = ASWebAuthenticationSession(
                url: url,
                callback: .customScheme(callbackScheme)
            ) { callbackURL, error in
                continuation.resume(returning: Self.result(callbackURL: callbackURL, error: error))
            }
            session.presentationContextProvider = self
            self.session = session
            if !session.start() {
                continuation.resume(returning: .failure(.failed("The sign-in sheet didn't open.")))
            }
        }
        session = nil
        return try result.get()
    }

    nonisolated private static func result(callbackURL: URL?, error: (any Error)?)
        -> Result<URL, WebAuthenticationError>
    {
        if let callbackURL {
            return .success(callbackURL)
        }
        if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
            return .failure(.cancelled)
        }
        return .failure(.failed(error?.localizedDescription ?? "The sign-in sheet closed."))
    }
}

extension SystemWebAuthenticator: ASWebAuthenticationPresentationContextProviding {
    /// The key window of the foreground scene, which the sheet covers.
    nonisolated public func presentationAnchor(for session: ASWebAuthenticationSession)
        -> ASPresentationAnchor
    {
        MainActor.assumeIsolated {
            #if os(iOS)
                let scenes = UIApplication.shared.connectedScenes.compactMap {
                    $0 as? UIWindowScene
                }
                let active = scenes.first { $0.activationState == .foregroundActive }
                let window = (active ?? scenes.first)?.keyWindow
                return window ?? ASPresentationAnchor()
            #else
                return NSApplication.shared.keyWindow ?? ASPresentationAnchor()
            #endif
        }
    }
}
