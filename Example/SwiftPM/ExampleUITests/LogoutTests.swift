import XCTest

final class LogoutTests: XCTestCase {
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
        let passwordPrompt = app.sheets["Save Password?"]
        // Trên simulator mới, iOS có thể hiện sheet sau khi Dashboard đã cập nhật.
        if passwordPrompt.waitForExistence(timeout: 15) {
            let dismiss = passwordPrompt.buttons["Not Now"]
            XCTAssertTrue(dismiss.wait(for: \.isHittable, toEqual: true, timeout: 5), app.debugDescription)
            dismiss.tap()
            XCTAssertTrue(passwordPrompt.waitForNonExistence(timeout: 10), app.debugDescription)
        }
        XCTAssertTrue(greeting.exists)
        XCTAssertTrue(employees.wait(for: \.isHittable, toEqual: true, timeout: 5), app.debugDescription)
        logout.tap()
        let alert = app.alerts.containing(.button, identifier: "Log out").element
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(greeting.exists)
        XCTAssertTrue(employees.wait(for: \.isHittable, toEqual: true, timeout: 5), app.debugDescription)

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
