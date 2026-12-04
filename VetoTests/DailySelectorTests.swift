import XCTest
@testable import Veto

final class DailySelectorTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    private var pool: [Drill] { AppModel.loadBundledPool(bundle: Bundle(for: AppModel.self)) }

    func testDayIndex() {
        XCTAssertEqual(DailySelector.dayIndex(for: date(2026, 12, 1), calendar: calendar), 1)
        XCTAssertEqual(DailySelector.dayIndex(for: date(2026, 12, 1, hour: 23), calendar: calendar), 1)
        XCTAssertEqual(DailySelector.dayIndex(for: date(2026, 12, 4), calendar: calendar), 4)
        XCTAssertEqual(DailySelector.dayIndex(for: date(2027, 1, 1), calendar: calendar), 32)
    }

    func testDateKey() {
        XCTAssertEqual(DailySelector.dateKey(for: date(2027, 3, 5), calendar: calendar), "2027-03-05")
    }

    func testSplitMixIsStable() {
        var rng = SeededGenerator(seed: 0)
        XCTAssertEqual(rng.next(), 0xE220_A839_7B1D_CDAF)
    }

    func testFourFlawedOneClean() {
        for day in 1...60 {
            let drills = DailySelector.drills(from: pool, dayIndex: day)
            XCTAssertEqual(drills.count, DailySelector.cardsPerDay, "day \(day)")
            XCTAssertEqual(drills.filter(\.isFlawed).count, DailySelector.flawedPerDay, "day \(day)")
            XCTAssertEqual(Set(drills.map(\.id)).count, drills.count, "day \(day)")
        }
    }

    /// Pinned to pipeline/selector.py so the Python side and every device agree.
    func testMatchesPythonMirror() {
        let expected: [Int: [String]] = [
            1: ["mkt-002", "fin-001", "ctr-005", "code-007", "mkt-004"],
            2: ["fin-003", "day-005", "mkt-007", "code-008", "fin-006"],
            3: ["ctr-007", "ctr-002", "mkt-003", "code-005", "code-002"],
            38: ["mkt-002", "fin-001", "ctr-005", "code-007", "ctr-008"],
        ]
        for (day, ids) in expected {
            XCTAssertEqual(DailySelector.drills(from: pool, dayIndex: day).map(\.id), ids, "day \(day)")
        }
    }

    func testNoFlawedRepeatWithinCycle() {
        let flawedCount = pool.filter(\.isFlawed).count
        let days = flawedCount / DailySelector.flawedPerDay
        var seen = Set<String>()
        for day in 1...days {
            for drill in DailySelector.drills(from: pool, dayIndex: day) where drill.isFlawed {
                XCTAssertFalse(seen.contains(drill.id), "\(drill.id) repeated by day \(day)")
                seen.insert(drill.id)
            }
        }
    }
}
