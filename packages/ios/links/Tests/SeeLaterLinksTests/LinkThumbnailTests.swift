import Testing

@testable import SeeLaterLinks

@Suite struct LinkThumbnailTests {
    @Test func aRepositoryShowsItsOwnersAvatar() {
        let url = LinkDisplay.githubAvatarURL("https://github.com/example-owner/example-repo")
        #expect(url?.absoluteString == "https://github.com/example-owner.png?size=256")
    }

    @Test func aProfileShowsItsOwnAvatar() {
        let url = LinkDisplay.githubAvatarURL("https://www.github.com/example-owner")
        #expect(url?.absoluteString == "https://github.com/example-owner.png?size=256")
    }

    @Test func gitHubsOwnPagesHaveNoAvatar() {
        #expect(LinkDisplay.githubAvatarURL("https://github.com/trending") == nil)
        #expect(LinkDisplay.githubAvatarURL("https://github.com/") == nil)
    }

    @Test func otherSitesHaveNoAvatar() {
        #expect(LinkDisplay.githubAvatarURL("https://example.com/example-owner/repo") == nil)
        #expect(LinkDisplay.githubAvatarURL("https://gist.github.com/example-owner/1") == nil)
    }
}
