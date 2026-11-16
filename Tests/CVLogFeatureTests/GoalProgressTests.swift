import Foundation
import XCTest
import CVDomain

/// ADR-021.
final class GoalProgressTests: XCTestCase {
    func testNoGoalMeansNoProgress() {
        XCTAssertNil(GoalProgress(value: 100, goal: nil))
        XCTAssertNil(GoalProgress(value: 100, goal: 0), "zero is not a goal")
        XCTAssertNil(GoalProgress(value: 100, goal: -5))
    }

    func testPartWayThroughTheDay() throws {
        let progress = try XCTUnwrap(GoalProgress(value: 456, goal: 1800))
        XCTAssertEqual(progress.remaining, 1344)
        XCTAssertFalse(progress.isOver)
        XCTAssertEqual(progress.fraction, 456.0 / 1800.0, accuracy: 1e-9)
    }

    func testExactlyAtGoalIsFullButNotOver() throws {
        let progress = try XCTUnwrap(GoalProgress(value: 1800, goal: 1800))
        XCTAssertEqual(progress.remaining, 0)
        XCTAssertFalse(progress.isOver)
        XCTAssertEqual(progress.fraction, 1)
    }

    func testOverGoalKeepsBarFullAndRemainingNegative() throws {
        let progress = try XCTUnwrap(GoalProgress(value: 1950, goal: 1800))
        XCTAssertTrue(progress.isOver)
        XCTAssertEqual(progress.remaining, -150)
        XCTAssertEqual(progress.fraction, 1)
    }

    func testNothingEatenYetIsEmpty() throws {
        let progress = try XCTUnwrap(GoalProgress(value: 0, goal: 60))
        XCTAssertEqual(progress.remaining, 60)
        XCTAssertEqual(progress.fraction, 0)
    }

    func testDecimalGramsAreExact() throws {
        let progress = try XCTUnwrap(GoalProgress(value: Decimal(string: "12.4")!, goal: 50))
        XCTAssertEqual(progress.remaining, Decimal(string: "37.6")!, "no Double rounding in the amounts")
    }
}
