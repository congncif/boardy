import XCTest

final class LogoutTests: XCTestCase {
    @MainActor
    func testDismissalSampleCanCloseFormSheetChain() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-BoardyDismissalSample"]
        app.launch()
        defer { app.terminate() }

        let open = app.buttons["Mở chuỗi A → B → C"]
        XCTAssertTrue(open.waitForExistence(timeout: 10), app.debugDescription)
        open.tap()

        let keep = app.buttons["dismissal.keep.3"]
        XCTAssertTrue(keep.waitForExistence(timeout: 10), app.debugDescription)
        attachScreenshot(named: "formSheet-chain-before-dismiss", app: app)
        keep.tap()
        XCTAssertTrue(app.staticTexts["Context A"].firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["snapshot.count.1"].waitForExistence(timeout: 5), app.debugDescription)
        attachScreenshot(named: "formSheet-chain-after-keeping-A", app: app)

        let close = app.buttons["dismissal.close.1"]
        XCTAssertTrue(close.waitForExistence(timeout: 5), app.debugDescription)
        close.tap()
        XCTAssertTrue(open.waitForExistence(timeout: 10), app.debugDescription)
        attachScreenshot(named: "formSheet-chain-after-returning-root", app: app)
    }

    private func attachScreenshot(named name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testCancelPreservesTheSessionAndConfirmationReturnsToGuestMode() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        defer { app.terminate() }

        let greeting = app.staticTexts["Hello, alice"]
        let guest = app.staticTexts["Not logged in yet"]
        let employees = app.buttons["Employee Management"]
        XCTAssertTrue(guest.waitForExistence(timeout: 10))
        app.buttons["Login"].tap()
        let username = app.textFields["username"]
        XCTAssertTrue(username.waitForExistence(timeout: 5))
        username.tap()
        username.typeText("alice")
        // LoginInteractor của Example chỉ dùng username. Để trống mật khẩu để iOS không đề nghị lưu.
        app.buttons["login.submit"].tap()

        let logout = app.buttons["Logout"]
        XCTAssertTrue(logout.waitForExistence(timeout: 10))
        XCTAssertTrue(greeting.exists)
        XCTAssertTrue(employees.isHittable)
        logout.tap()
        let alert = app.alerts.containing(.button, identifier: "Log out").element
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(greeting.exists)
        XCTAssertTrue(employees.isHittable)

        logout.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Log out"].tap()
        XCTAssertTrue(guest.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Login"].isHittable)
        XCTAssertFalse(employees.exists)
        XCTAssertFalse(greeting.exists)
        XCTAssertFalse(logout.exists)
    }
}
