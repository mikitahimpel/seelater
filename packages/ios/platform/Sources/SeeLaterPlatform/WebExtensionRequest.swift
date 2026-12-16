#if os(iOS)
import Foundation
import SafariServices

public enum WebExtensionRequest {
    public static func message(in context: NSExtensionContext) -> Any? {
        let item = context.inputItems.first as? NSExtensionItem
        return item?.userInfo?[SFExtensionMessageKey]
    }

    public static func reply(_ answer: [String: String], to context: NSExtensionContext) {
        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: answer]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }
}
#endif
