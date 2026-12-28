import SwiftUI
import XCTest
@testable import Gnomon

@MainActor
final class LocalizationTests: XCTestCase {
    func testLocalizedInterface() throws {
        let language = try XCTUnwrap(Bundle.main.preferredLocalizations.first)
        let names = ["en": "Brightness Up", "ko": "밝기 높이기", "ja": "明るくする", "zh-Hans": "调高亮度"]
        XCTAssertEqual(HotkeyAction.brightnessUp.displayName, names[language])
        XCTAssertEqual(Bundle.main.developmentLocalization, "en")
        #if DEBUG
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "Gnomon Test")
        #endif
        let failure = M1DDCClient.ClientError.displayNotFound(slot: 42)
        XCTAssertEqual(failure.diagnosticDescription, "Display at slot 42 not found")
        let error = try XCTUnwrap(failure.errorDescription)
        XCTAssertTrue(error.contains("42"))
        XCTAssertEqual(error.contains("Display"), language == "en")
        for category in LuxCategory.allCases {
            let phrases = try XCTUnwrap(WittyLabels.phrases[category])
            XCTAssertEqual(Set(phrases).count, 10)
            XCTAssertFalse(phrases.contains(where: \.isEmpty))
        }
    }

    func testUnsupportedLanguageFallsBackToEnglish() {
        let resource = LocalizedStringResource("Show Window", locale: Locale(identifier: "fr"))
        XCTAssertEqual(String(localized: resource), "Show Window")
    }

    func testCatalogsHaveMatchingKeys() throws {
        var english: Set<String> = []
        for language in ["en", "ja", "ko", "zh-Hans"] {
            let resources = try XCTUnwrap(Bundle.main.resourceURL)
            let url = resources.appending(path: "\(language).lproj/Localizable.strings")
            let data = try Data(contentsOf: url)
            let values = try PropertyListDecoder().decode([String: String].self, from: data)
            XCTAssertFalse(values.values.contains(where: \.isEmpty))
            if language == "en" { english = Set(values.keys) }
            XCTAssertEqual(Set(values.keys), english)
            let format = try XCTUnwrap(values["Remember %lld%% at %lld lx"])
            let label = String(format: format, Int64(37), Int64(88))
            XCTAssertTrue(label.contains("37%"))
            XCTAssertTrue(label.contains("88 lx"))
        }
    }
}

extension AutoLoopControllerTests {
    /// Opt in by setting TEST_RUNNER_GNOMON_SHOTS to an existing output directory.
    func testLocalizedScreens() async throws {
        guard let path = ProcessInfo.processInfo.environment["GNOMON_SHOTS"] else { return }
        let directory = URL(filePath: path, directoryHint: .isDirectory)
        let controller = makeController()
        await controller.start()
        defer { controller.stop() }
        try await waitUntil { controller.nextSyncAt != nil }
        let onboarding = OnboardingViewModel()
        let displayName = "Studio 4K"
        onboarding.ddcState = .passed(detail: String(localized: "Detected: \(displayName)"))
        onboarding.luxState = .failed(
            detail: String(localized: "macOS auto-brightness must be enabled in System Settings → Displays")
        )
        try await render(
            OnboardingWindow(viewModel: onboarding) {}.frame(width: 520, height: 580),
            named: "onboarding", in: directory
        )
        let main = MainWindow(controller: controller)
        try await render(
            main.content(isWindowVisible: true).frame(width: 960, height: 620),
            named: "auto", in: directory
        )
        controller.userSetBrightness(37)
        try await render(
            main.content(isWindowVisible: true).frame(width: 960, height: 620),
            named: "manual", in: directory
        )
        controller.rememberCalibration()
        try await render(
            SettingsWindow(controller: controller).frame(width: 480, height: 1500),
            named: "settings", in: directory
        )
    }

    private func render(_ view: some View, named name: String, in directory: URL) async throws {
        let language = try XCTUnwrap(Bundle.main.preferredLocalizations.first)
        let host = NSHostingView(rootView: view.environment(\.controlActiveState, .active))
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: host.fittingSize),
            styleMask: .borderless, backing: .buffered, defer: false
        )
        window.contentView = host
        window.appearance = NSAppearance(named: .aqua)
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(250))
        host.layoutSubtreeIfNeeded()
        XCTAssertFalse(window.isVisible)
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try data.write(to: directory.appending(path: "\(language)-\(name).png"))
    }
}
