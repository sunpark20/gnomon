import ReportKit
import XCTest
@testable import Gnomon

final class ReportLinksTests: XCTestCase {
    @MainActor
    func testSupportLinkUsesGitHubSponsors() throws {
        let url = try XCTUnwrap(SettingsWindow.sponsorsURL)
        XCTAssertEqual(url.absoluteString, "https://github.com/sponsors/sunpark20")
    }

    func testGnomonTargetUsesTheHomepageForm() throws {
        let target = ReportTarget(
            appID: "gnomon",
            displayName: "Gnomon",
            template: "gnomon-bug.yml"
        )
        let metadata = ReportMetadata(
            version: "1.7.2",
            build: "1",
            os: "macOS 15.0",
            device: "Mac"
        )

        let link = try XCTUnwrap(target.report(metadata: metadata))
        let components = try XCTUnwrap(URLComponents(url: link.url, resolvingAgainstBaseURL: false))
        let values = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).compactMap { item in
            item.value.map { (item.name, $0) }
        })

        XCTAssertEqual(components.host, "ninjaturtle.win")
        XCTAssertEqual(components.path, "/report")
        XCTAssertEqual(values["app"], "gnomon")
        XCTAssertNil(values["labels"])
        XCTAssertNil(values["body"])
    }
}
