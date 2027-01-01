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
        let password = app.secureTextFields["password"]
        password.tap()
        password.typeText("example")
        app.buttons["login.submit"].tap()

        let logout = app.buttons["Logout"]
        XCTAssertTrue(logout.waitForExistence(timeout: 5))
        // iOS có thể đề nghị lưu mật khẩu sau khi alert logout đã mở.
        let prompt = app.sheets["Save Password?"]
        addUIInterruptionMonitor(withDescription: "Save Password?") { sheet in
            guard sheet.label == "Save Password?", sheet.buttons["Not Now"].exists else { return false }
            sheet.buttons["Not Now"].tap()
            return true
        }
        func ready(_ button: XCUIElement) -> XCUIElement {
            if button.wait(for: \.isHittable, toEqual: true, timeout: 2), !prompt.exists { return button }
            if prompt.waitForExistence(timeout: 2) {
                let dismiss = prompt.buttons["Not Now"]
                XCTAssertTrue(dismiss.wait(for: \.isHittable, toEqual: true, timeout: 5), app.debugDescription)
                dismiss.tap()
                XCTAssertTrue(prompt.waitForNonExistence(timeout: 10), app.debugDescription)
            }
            XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 5), app.debugDescription)
            return button
        }
        XCTAssertTrue(greeting.exists)
        _ = ready(employees)
        ready(logout).tap()
        let alert = app.alerts.containing(.button, identifier: "Log out").element
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        ready(alert.buttons["Cancel"]).tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(greeting.exists)
        _ = ready(employees)

        ready(logout).tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        ready(alert.buttons["Log out"]).tap()
        XCTAssertTrue(guest.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Login"].isHittable)
        XCTAssertFalse(employees.exists)
        XCTAssertFalse(greeting.exists)
        XCTAssertFalse(logout.exists)
    }
}
