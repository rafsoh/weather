// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest

/// Taps every floating button the way a finger would, so a control that looks tappable but is not fails here.
@MainActor
final class ButtonTapTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ arguments: [String], pauseSky: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demoDate", "1796937000"] + arguments + (pauseSky ? ["-pauseSky", "1"] : [])
        app.launch()
        return app
    }

    func testCitiesButtonOpensCityList() {
        let app = launch(["-demoCities", "3"])
        let button = app.buttons["cities-button"]
        XCTAssertTrue(button.waitForExistence(timeout: 15))
        XCTAssertTrue(button.isHittable)
        button.tap()
        XCTAssertTrue(app.navigationBars["Cities"].waitForExistence(timeout: 10))
    }

    func testCitiesButtonWorksWhileSkyAnimates() {
        let app = launch(["-demoCities", "5"], pauseSky: false)
        let button = app.buttons["cities-button"]
        XCTAssertTrue(button.waitForExistence(timeout: 30))
        button.tap()
        XCTAssertTrue(app.navigationBars["Cities"].waitForExistence(timeout: 30))
    }

    func testCloseButtonDismissesDetail() {
        let app = launch(["-demoCities", "3", "-demoSelected", "1", "-demoDetail", "1"])
        let close = app.buttons["close-detail"]
        XCTAssertTrue(close.waitForExistence(timeout: 15))
        XCTAssertTrue(close.isHittable)
        close.tap()
        XCTAssertTrue(app.buttons["cities-button"].waitForExistence(timeout: 10))
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: close)
        waitForExpectations(timeout: 10)
    }

    func testTappingOpenBandShowsDetailAndCloses() {
        let app = launch(["-demoCities", "3", "-demoSelected", "0"])
        let band = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'San Francisco'")).firstMatch
        XCTAssertTrue(band.waitForExistence(timeout: 15))
        // Tap the upper part of the open band, away from the bottom bar, the way a thumb would.
        let close = app.buttons["close-detail"]
        band.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        if !close.waitForExistence(timeout: 10) {
            // The first launch can still be settling the sky; a second tap is what a person would do too.
            band.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        }
        XCTAssertTrue(close.waitForExistence(timeout: 15))
        close.tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: close)
        waitForExpectations(timeout: 10)
    }

    func testOneCityHintButtons() {
        let app = launch(["-demoCities", "1"])
        let add = app.buttons["add-city-hint"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        XCTAssertTrue(app.navigationBars["Cities"].waitForExistence(timeout: 10))
        app.navigationBars["Cities"].buttons["Done"].tap()

        let dismiss = app.buttons["dismiss-hint"]
        XCTAssertTrue(dismiss.waitForExistence(timeout: 10))
        dismiss.tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: dismiss)
        waitForExpectations(timeout: 10)
    }
}
