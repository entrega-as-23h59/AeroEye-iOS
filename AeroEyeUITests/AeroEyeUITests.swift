//
//  AeroEyeUITests.swift
//  AeroEyeUITests
//
//  Created by Ruben Alves on 29/10/2026.
//

import XCTest

final class AeroEyeUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testLoginAndTabNavigation() throws {
        let app = XCUIApplication()
        app.launch()

        let identifierField = app.textFields["Identifier"]
        XCTAssertTrue(identifierField.waitForExistence(timeout: 8))
        identifierField.tap()
        identifierField.typeText("demo@aeroeye.com")

        let passcodeField = app.secureTextFields["Passcode"]
        XCTAssertTrue(passcodeField.waitForExistence(timeout: 3))
        passcodeField.tap()
        passcodeField.typeText("password")

        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Enter console'")).firstMatch.tap()

        XCTAssertTrue(app.staticTexts["Fleet"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Machines"].waitForExistence(timeout: 3))

        app.buttons["Drone"].tap()
        XCTAssertTrue(app.staticTexts["LIVE STREAM"].waitForExistence(timeout: 3))
        app.buttons["Close live stream"].tap()

        app.buttons["AR Scan"].tap()
        XCTAssertTrue(app.staticTexts["AR MODE"].waitForExistence(timeout: 5))
        app.buttons["Close AR scan"].tap()

        XCTAssertTrue(app.staticTexts["Fleet"].waitForExistence(timeout: 3))
    }

    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            // This measures how long it takes to launch your application.
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
}
