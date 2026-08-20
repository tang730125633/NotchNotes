import XCTest
@testable import NotchNotes

final class TeleprompterScrollTests: XCTestCase {
    func testOffsetAdvancesAtSpeedAndStopsAtEnd() {
        XCTAssertEqual(
            TeleprompterScroll.nextOffset(current: 10, speed: 40, elapsed: 0.5, maximum: 100),
            30
        )
        XCTAssertEqual(
            TeleprompterScroll.nextOffset(current: 90, speed: 40, elapsed: 0.5, maximum: 100),
            100
        )
    }
}
