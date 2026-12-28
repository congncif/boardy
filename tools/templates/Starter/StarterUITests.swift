import XCTest

final class StarterUITests: XCTestCase {
    func testCheckoutThenReceipt() {
        let app = XCUIApplication()
        app.launch()
        for entry in ["Start", "Done"] {
            for title in [entry, "Checkout · Continue", "Receipt · Continue"] {
                let button = app.buttons[title]
                guard button.waitForExistence(timeout: 10) else {
                    XCTFail("Không tìm thấy " + title)
                    return
                }
                button.tap()
            }
            XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10))
        }
    }
}
