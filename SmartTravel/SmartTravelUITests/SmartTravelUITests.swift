import XCTest

final class SmartTravelUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testRoutePlannerHappyPathUIElementsExist() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.textFields["originField"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["destinationField"].exists)
        XCTAssertTrue(app.buttons["calculateRouteButton"].exists)

        app.textFields["originField"].tap()
        app.textFields["originField"].typeText("Madison WI")

        app.textFields["destinationField"].tap()
        app.textFields["destinationField"].typeText("Milwaukee WI")

        XCTAssertTrue(app.buttons["calculateRouteButton"].isEnabled)
        // Calculating a real MapKit route can be flaky in CI/simulator without network;
        // assert the primary controls are present for the happy-path shell.
        app.tabBars.buttons["Savings"].tap()
        XCTAssertTrue(app.textFields["distanceField"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["calculateSavingsButton"].exists)
    }
}
