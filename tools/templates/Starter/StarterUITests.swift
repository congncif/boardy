import XCTest

final class StarterUITests: XCTestCase {
    func testCheckoutThenReceipt() {
        let app = XCUIApplication()
        app.launch()
        for title in ["Start", "Checkout · Continue", "Receipt · Continue", "Done"] {
            let button = app.buttons[title]
            guard button.waitForExistence(timeout: 10) else {
                XCTFail("Không tìm thấy " + title)
                return
            }
            if title != "Done" { button.tap() }
        }
    }
}
