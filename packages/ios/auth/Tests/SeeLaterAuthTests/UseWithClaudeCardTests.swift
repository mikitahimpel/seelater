import Foundation
import Testing
@testable import SeeLaterAuth

struct UseWithClaudeCardTests {
    @Test func showsTheAddressWithoutItsScheme() {
        let url = URL(string: "https://seelater.example.com/mcp")!
        #expect(UseWithClaudeCard.shownAddress(url) == "seelater.example.com/mcp")
    }

    @Test func keepsAnAddressWithoutAScheme() {
        let url = URL(string: "seelater.example.com/mcp")!
        #expect(UseWithClaudeCard.shownAddress(url) == "seelater.example.com/mcp")
    }
}
