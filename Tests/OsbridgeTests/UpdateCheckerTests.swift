import Foundation
import Testing
@testable import Osbridge

struct UpdateCheckerTests {
    @Test func normalizesVersionPrefix() {
        #expect(AppVersion.normalize("v1.0.0") == "1.0.0")
        #expect(AppVersion.normalize("V1.2.3") == "1.2.3")
        #expect(AppVersion.normalize(" 1.0.0 ") == "1.0.0")
    }

    @Test func comparesSemanticVersions() {
        #expect(AppVersion.compare("1.0.0", "1.0.1") == .orderedAscending)
        #expect(AppVersion.compare("1.0.9", "1.1.0") == .orderedAscending)
        #expect(AppVersion.compare("1.9.0", "2.0.0") == .orderedAscending)
        #expect(AppVersion.compare("1.0", "1.0.0") == .orderedSame)
        #expect(AppVersion.compare("v1.2.0", "1.2.0") == .orderedSame)
        #expect(AppVersion.isNewer("1.0.1", than: "1.0.0"))
        #expect(AppVersion.isNewer("1.0.0", than: "1.0.0") == false)
        #expect(AppVersion.isNewer("1.0.0", than: "1.0.1") == false)
    }

    @Test func parsesGitHubLatestRelease() throws {
        let json = """
        {
          "tag_name": "v1.2.0",
          "html_url": "https://github.com/eat-bnanana/Osbridge/releases/tag/v1.2.0",
          "body": "修复若干问题",
          "assets": [
            {
              "name": "Osbridge-1.2.0-macOS.zip",
              "browser_download_url": "https://github.com/eat-bnanana/Osbridge/releases/download/v1.2.0/Osbridge-1.2.0-macOS.zip"
            }
          ]
        }
        """
        let release = try UpdateChecker.parse(Data(json.utf8))
        #expect(release.version == "1.2.0")
        #expect(release.tagName == "v1.2.0")
        #expect(release.pageURL.absoluteString == "https://github.com/eat-bnanana/Osbridge/releases/tag/v1.2.0")
        #expect(release.downloadURL?.absoluteString == "https://github.com/eat-bnanana/Osbridge/releases/download/v1.2.0/Osbridge-1.2.0-macOS.zip")
        #expect(release.notes == "修复若干问题")
    }

    @Test func rejectsInvalidReleasePayload() {
        #expect(throws: UpdateCheckError.self) {
            try UpdateChecker.parse(Data("{}".utf8))
        }
    }
}
