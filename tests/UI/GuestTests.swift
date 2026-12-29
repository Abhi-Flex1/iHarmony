import XCTest

final class GuestTests: XCTestCase {
    let guest = XCUIApplication(bundleIdentifier: "dev.abhiflex1.iharmony")

    func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        guest.descendants(matching: .any)["guestDisplay"].coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
    }

    func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor func requireFullscreen() throws {
        let display = guest.descendants(matching: .any)["guestDisplay"]
        XCTAssertTrue(display.waitForExistence(timeout: 180))
        XCTAssertEqual(display.frame, guest.frame)
        for label in ["Back", "Home", "Recents"] {
            XCTAssertFalse(guest.buttons[label].exists)
        }
        XCTAssertFalse(guest.segmentedControls.firstMatch.exists)
    }

    @MainActor func testConsole() throws {
        try requireFullscreen()
        guest.descendants(matching: .any)["guestDisplay"].tap(withNumberOfTaps: 1, numberOfTouches: 2)
        let button = guest.buttons["Display"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        capture("Serial log")
        button.tap()
        try requireFullscreen()
    }

    @MainActor func testUnlock() throws {
        try requireFullscreen()
        XCTAssertEqual(guest.state, .runningForeground)
        capture("Lock screen")
        point(0.50, 0.9).press(forDuration: 0.12, thenDragTo: point(0.50, 0.22),
                                 withVelocity: .default, thenHoldForDuration: 0)
        sleep(14)
        capture("After swipe")
        XCTAssertEqual(guest.state, .runningForeground)
    }

    @MainActor func testCalculator() throws {
        try requireFullscreen()
        XCTAssertEqual(guest.state, .runningForeground)
        point(0.858, 0.126).tap()
        sleep(14)
        capture("After tapping Calculator")
        XCTAssertEqual(guest.state, .runningForeground)
    }
}
