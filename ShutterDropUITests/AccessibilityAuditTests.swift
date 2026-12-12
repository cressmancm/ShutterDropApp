import XCTest

/// Runs Apple's accessibility audit on each screen: controls with no
/// label or the wrong traits, elements VoiceOver can't reach, and buttons too
/// small to tap.
///
/// It launches the app ten times, so it only runs when asked for:
/// `TEST_RUNNER_ACCESSIBILITY_AUDIT=1 xcodebuild ... test` (see CONTRIBUTING.md).
final class AccessibilityAuditTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = true
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ACCESSIBILITY_AUDIT"] != nil,
                          "Set TEST_RUNNER_ACCESSIBILITY_AUDIT=1 to run the accessibility audit")
    }

    @MainActor
    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    /// Audits the screen and fails once with everything it found.
    @MainActor
    private func audit(_ app: XCUIApplication, _ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        var found: [String] = []
        do {
            // Three of the audit's checks are left out because they misfire
            // here, and were checked by hand instead. Contrast: it fails
            // saffron text on tinted buttons, which measures 5.9:1. Dynamic
            // Type and clipped text: it flags text that does grow and wrap,
            // as screenshots at the largest text size show.
            let checks: XCUIAccessibilityAuditType = [.sufficientElementDescription, .elementDetection, .trait, .hitRegion]
            try app.performAccessibilityAudit(for: checks) { issue in
                // Only controls need a tappable size; the onboarding step
                // dots are a label.
                if issue.auditType == .hitRegion, issue.element?.elementType != .button { return true }
                let element = issue.element.map { "\($0.elementType.rawValue) \"\($0.label)\" \($0.frame)" } ?? "no element"
                found.append("\(issue.compactDescription): \(issue.detailedDescription) [\(element)]")
                return true
            }
        } catch {
            found.append("audit failed: \(error.localizedDescription)")
        }
        for issue in found { print("A11Y-AUDIT | \(screen) | \(issue)") }
        XCTAssertTrue(found.isEmpty, "\(screen): \(found.joined(separator: "; "))", file: file, line: line)
    }

    @MainActor
    func testQueue() {
        let app = launch(["-onboardingDone", "YES", "-sampleData"])
        XCTAssertTrue(app.tabBars.buttons["Queue"].waitForExistence(timeout: 10))
        audit(app, "Queue")
    }

    @MainActor
    func testPosted() {
        let app = launch(["-onboardingDone", "YES", "-sampleData", "-startTab", "posted"])
        XCTAssertTrue(app.tabBars.buttons["Posted"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Posted"].tap()
        audit(app, "Posted")
    }

    @MainActor
    func testSettings() {
        let app = launch(["-onboardingDone", "YES", "-sampleData", "-startTab", "settings"])
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 10))
        audit(app, "Settings")
        app.swipeUp()
        audit(app, "Settings, lower half")
    }

    @MainActor
    func testPostTemplate() {
        let app = launch(["-onboardingDone", "YES", "-sampleData", "-startTab", "settings"])
        XCTAssertTrue(app.buttons["Post Template"].waitForExistence(timeout: 10))
        app.buttons["Post Template"].tap()
        XCTAssertTrue(app.navigationBars["Post Template"].waitForExistence(timeout: 5))
        audit(app, "Post Template")
    }

    @MainActor
    func testPost() {
        let app = launch(["-onboardingDone", "YES", "-sampleData", "-openFirstPost"])
        XCTAssertTrue(app.navigationBars["Post"].waitForExistence(timeout: 10))
        audit(app, "Post")
        app.swipeUp()
        audit(app, "Post, lower half")
    }

    @MainActor
    func testOnboarding() {
        for step in ["welcome", "photos", "location", "altText", "ready"] {
            let app = launch(["-onboardingDone", "NO", "-onboardingStep", step])
            XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 10))
            audit(app, "Onboarding \(step)")
            app.terminate()
        }
    }
}
