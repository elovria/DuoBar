import Foundation
import Testing
@testable import DuoBar

struct FeedbackTests {
    @MainActor @Test func issueLink() throws {
        let draft = FeedbackDraft()
        #expect(draft.destination.url.absoluteString == "https://github.com/elovria/DuoBar/issues/new")
        draft.title = "C++ & 100% #1"
        draft.message = "繁體中文\n日本語 ?body=x&url=other + 😀"
        let target = draft.destination
        #expect(target.copyText == nil)
        let parts = try #require(URLComponents(url: target.url, resolvingAgainstBaseURL: false))
        #expect(parts.scheme == "https" && parts.host == "github.com")
        #expect(parts.path == "/elovria/DuoBar/issues/new")
        #expect(parts.percentEncodedQuery?.contains("+") == false)
        #expect(parts.queryItems == [
            URLQueryItem(name: "title", value: draft.title),
            URLQueryItem(name: "body", value: draft.message)
        ])
        draft.includeVersion = true
        #expect(draft.body.hasSuffix("DuoBar " + UpdateChecker.currentVersion))
        draft.clear()
        #expect(draft.isEmpty)
    }

    @MainActor @Test func longDraftIsNotTruncated() throws {
        let draft = FeedbackDraft()
        draft.title = "Test"
        draft.message = String(repeating: "长文 😀 ", count: 1500)
        #expect(draft.destination.url == FeedbackDraft.newIssue)
        #expect(draft.destination.copyText == draft.title + "\n\n" + draft.message)
        #expect(!draft.isEmpty)
    }

    @Test func groupsRemainStableAfterLanguageChange() {
        let groups = Dictionary(grouping: IndicatorKind.allCases, by: \.group)
        for language in AppLanguage.allCases where language != .system {
            L10n.$override.withValue(language) {
                for group in IndicatorKind.Group.allCases {
                    let items = IndicatorKind.allCases.filter { $0.group == group }
                    #expect(!items.isEmpty && items == groups[group])
                    #expect(!group.title.isEmpty)
                }
            }
        }
    }

    @Test(arguments: ["arm64", "x86_64"])
    func universalInstaller(_ arch: String) {
        let files = ["notes.txt", "DuoBar-arm64.dmg", "DuoBar-x86_64.dmg", "DuoBar-1.7.0-universal.dmg"]
        #expect(UpdateChecker.installerIndex(in: files, architecture: arch) == 3)
        #expect(UpdateChecker.installerIndex(in: Array(files.dropLast()), architecture: arch) == (arch == "arm64" ? 1 : 2))
        let incompatible = arch == "arm64" ? files[2] : files[1]
        #expect(UpdateChecker.installerIndex(in: [incompatible], architecture: arch) == nil)
        #expect(UpdateChecker.installerIndex(in: ["DuoBar.dmg"], architecture: arch) == 0)
    }
}
