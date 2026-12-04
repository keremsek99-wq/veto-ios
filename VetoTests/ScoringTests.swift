import XCTest
@testable import Veto

final class ScoringTests: XCTestCase {
    private func drill(flawLine: Int?) -> Drill {
        Drill(
            id: "t-1", track: .finance, source: "Test", lines: ["a", "b", "c"],
            flawLine: flawLine, flawType: flawLine == nil ? nil : .numberDrift,
            headline: "h", explanation: "e"
        )
    }

    func testOutcomes() {
        let flawed = drill(flawLine: 1)
        XCTAssertEqual(Scoring.outcome(for: flawed, decision: .veto, selectedLine: 1), .caught)
        XCTAssertEqual(Scoring.outcome(for: flawed, decision: .veto, selectedLine: 0), .wrongLine)
        XCTAssertEqual(Scoring.outcome(for: flawed, decision: .trust, selectedLine: nil), .missed)
        let clean = drill(flawLine: nil)
        XCTAssertEqual(Scoring.outcome(for: clean, decision: .trust, selectedLine: nil), .cleared)
        XCTAssertEqual(Scoring.outcome(for: clean, decision: .veto, selectedLine: 2), .falseAlarm)
    }

    func testPointsScaleWithConfidence() {
        XCTAssertEqual(Scoring.points(for: .caught, confidence: 50), 10)
        XCTAssertEqual(Scoring.points(for: .caught, confidence: 100), 20)
        XCTAssertEqual(Scoring.points(for: .caught, confidence: 80), 16)
        XCTAssertEqual(Scoring.points(for: .wrongLine, confidence: 100), 3)
        XCTAssertEqual(Scoring.points(for: .missed, confidence: 50), -6)
        XCTAssertEqual(Scoring.points(for: .missed, confidence: 100), -22)
        XCTAssertEqual(Scoring.points(for: .cleared, confidence: 100), 14)
        XCTAssertEqual(Scoring.points(for: .falseAlarm, confidence: 100), -16)
        // Out-of-range bets are clamped, never rewarded.
        XCTAssertEqual(Scoring.points(for: .caught, confidence: 140), 20)
        XCTAssertEqual(Scoring.points(for: .missed, confidence: 10), -6)
    }

    func testConfidentMissCostsMoreThanConfidentCatchEarns() {
        XCTAssertGreaterThan(abs(Scoring.points(for: .missed, confidence: 100)), Scoring.points(for: .caught, confidence: 100))
    }

    func testScoreIsClamped() {
        XCTAssertEqual(Scoring.apply(30, to: 990), 1000)
        XCTAssertEqual(Scoring.apply(-30, to: 10), 0)
        XCTAssertEqual(Scoring.apply(12, to: 600), 612)
    }

    func testTiers() {
        XCTAssertEqual(Tier.forScore(0), .trusting)
        XCTAssertEqual(Tier.forScore(499), .trusting)
        XCTAssertEqual(Tier.forScore(500), .wary)
        XCTAssertEqual(Tier.forScore(Scoring.startScore), .wary)
        XCTAssertEqual(Tier.forScore(700), .sharp)
        XCTAssertEqual(Tier.forScore(850), .unfoolable)
        XCTAssertEqual(Tier.wary.progress(score: 600), 0.5, accuracy: 1e-9)
        XCTAssertEqual(Tier.unfoolable.progress(score: 900), 1)
    }

    func testCorrectCalls() {
        XCTAssertTrue(Outcome.caught.isCorrectCall)
        XCTAssertTrue(Outcome.wrongLine.isCorrectCall)
        XCTAssertTrue(Outcome.cleared.isCorrectCall)
        XCTAssertFalse(Outcome.missed.isCorrectCall)
        XCTAssertFalse(Outcome.falseAlarm.isCorrectCall)
    }
}

final class StatsTests: XCTestCase {
    private func answer(_ outcome: Outcome, flaw: FlawType?, confidence: Int = 80) -> Answer {
        Answer(
            id: UUID(), drillID: "x", mode: .daily, dayIndex: 1, decision: .veto, selectedLine: 0,
            confidence: confidence, outcome: outcome, points: 0, flawType: flaw, date: Date()
        )
    }

    func testStreak() {
        XCTAssertEqual(Stats.streak(completedDays: [3, 4, 5], today: 5), 3)
        XCTAssertEqual(Stats.streak(completedDays: [3, 4, 5], today: 6), 3, "today not done yet keeps yesterday's streak")
        XCTAssertEqual(Stats.streak(completedDays: [3, 5], today: 5), 1)
        XCTAssertEqual(Stats.streak(completedDays: [3, 4], today: 6), 0)
        XCTAssertEqual(Stats.streak(completedDays: [], today: 6), 0)
    }

    func testBlindSpotsBestFirstAndOnlyMet() {
        let answers = [
            answer(.caught, flaw: .unitSlip), answer(.caught, flaw: .unitSlip),
            answer(.missed, flaw: .yesMan), answer(.caught, flaw: .yesMan), answer(.wrongLine, flaw: .yesMan),
            answer(.cleared, flaw: nil),
        ]
        let spots = Stats.blindSpots(answers)
        XCTAssertEqual(spots.map(\.flawType), [.unitSlip, .yesMan])
        XCTAssertEqual(spots.last?.percent, 33)
    }

    func testCalibrationNeedsMinimum() {
        let few = (0..<4).map { _ in answer(.caught, flaw: .unitSlip) }
        XCTAssertNil(Stats.calibration(few))
        let many = (0..<8).map { i in answer(i < 6 ? .caught : .missed, flaw: .unitSlip, confidence: 90) }
        let summary = Stats.calibration(many)
        XCTAssertEqual(summary?.confidence, 90)
        XCTAssertEqual(summary?.accuracy, 75)
        XCTAssertEqual(summary?.count, 8)
    }
}

final class EntitlementTests: XCTestCase {
    func testGrants() {
        let now = Date()
        XCTAssertTrue(ProEntitlement.grants(productID: ProEntitlement.yearlyID, revocationDate: nil, expirationDate: now.addingTimeInterval(60), now: now))
        XCTAssertFalse(ProEntitlement.grants(productID: ProEntitlement.yearlyID, revocationDate: nil, expirationDate: now.addingTimeInterval(-60), now: now))
        XCTAssertFalse(ProEntitlement.grants(productID: ProEntitlement.monthlyID, revocationDate: now, expirationDate: nil, now: now))
        XCTAssertFalse(ProEntitlement.grants(productID: "other.product", revocationDate: nil, expirationDate: nil, now: now))
    }
}
