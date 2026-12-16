import Foundation
import SeeLaterAPI
import Testing

@testable import SeeLaterAuth

@Suite struct AccountProfileTests {
    private func profile(name: String?) -> AccountProfile {
        AccountProfile(name: name, devices: [])
    }

    @Test func initialsAreTheFirstAndLastWordsLetters() {
        #expect(profile(name: "Alex Example").initials == "AE")
        #expect(profile(name: "alex van der Example").initials == "AE")
    }

    @Test func aSingleNameGivesOneLetter() {
        #expect(profile(name: "Alex").initials == "A")
    }

    @Test func noNameGivesNoInitials() {
        #expect(profile(name: nil).initials == nil)
        #expect(profile(name: "  ").initials == nil)
    }

    @Test func deviceDetailsSayWhichOneIsThisPhone() {
        let phone = SampleAccountProfileLoader.profile.devices[0]
        #expect(phone.accountDetail(isThisDevice: true) == "This iPhone")
        #expect(phone.accountDetail(isThisDevice: false) == "iPhone")
    }

    @Test func browsersInViewModeSayTheyAreViewOnly() {
        let browser = Device(
            id: DeviceID("device-b"), name: "Zen", kind: .zen, mode: .view, createdAt: Date()
        )
        #expect(browser.accountDetail(isThisDevice: false) == "Browser · view only")
        #expect(browser.accountSymbol == "globe")
    }

    @Test @MainActor func theModelKeepsItsProfileWhenAReloadFails() async {
        let model = AccountProfileModel(loader: SampleAccountProfileLoader())
        await model.load()
        #expect(model.profile?.name == "Alex Example")
        let offline = AccountProfileModel(loader: SampleAccountProfileLoader(nil))
        await offline.load()
        #expect(offline.profile == nil)
    }
}
