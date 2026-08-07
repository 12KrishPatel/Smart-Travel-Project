import XCTest

final class SmartTravelUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTabBarShowsMapEmissionsGarage() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.tabBars.buttons["Map"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Emissions"].exists)
        XCTAssertTrue(app.tabBars.buttons["Garage"].exists)

        XCTAssertTrue(app.buttons["mapSearchBar"].exists)
        XCTAssertTrue(app.buttons["mapAvatarButton"].exists)
        XCTAssertTrue(app.buttons["recenterButton"].exists)
    }

    func testSearchSheetOpensAndAcceptsQuery() throws {
        let app = XCUIApplication()
        app.launch()

        app.buttons["mapSearchBar"].tap()
        let field = app.textFields["mapDestinationField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Madison WI")

        // Resolving a real MapKit completion/route can be flaky in CI/simulator without network;
        // this test only asserts the search sheet is reachable and accepts input, matching the
        // "happy path shell" spirit of the old route-planner test.
        app.buttons["Cancel"].tap()
    }

    func testEmissionsTabShowsRangePickerAndHero() throws {
        let app = XCUIApplication()
        app.launch()

        app.tabBars.buttons["Emissions"].tap()
        XCTAssertTrue(app.navigationBars["Emissions"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Month"].exists)
        XCTAssertTrue(app.buttons["Year"].exists)
        XCTAssertTrue(app.buttons["All"].exists)
    }

    func testGarageTabShowsAddVehicleAffordance() throws {
        let app = XCUIApplication()
        app.launch()

        app.tabBars.buttons["Garage"].tap()
        XCTAssertTrue(app.navigationBars["Garage"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["addVehicleButton"].exists)
    }
}
