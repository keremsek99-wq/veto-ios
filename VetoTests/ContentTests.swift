import XCTest
@testable import Veto

final class ContentTests: XCTestCase {
    private var pool: [Drill] { AppModel.loadBundledPool(bundle: Bundle(for: AppModel.self)) }

    func testBundledPoolLoads() {
        XCTAssertGreaterThanOrEqual(pool.count, 48, "drills.json must be bundled and every drill valid")
    }

    func testIDsUnique() {
        XCTAssertEqual(Set(pool.map(\.id)).count, pool.count)
    }

    func testCoverage() {
        for track in Track.allCases {
            XCTAssertGreaterThanOrEqual(pool.filter { $0.track == track }.count, 6, track.rawValue)
        }
        for type in FlawType.allCases {
            XCTAssertGreaterThanOrEqual(pool.filter { $0.flawType == type }.count, 3, type.rawValue)
        }
        XCTAssertGreaterThanOrEqual(pool.filter { !$0.isFlawed }.count, 8, "enough clean cards to keep TRUST honest")
    }

    func testLinesFitTheCard() {
        for drill in pool {
            for line in drill.lines {
                XCTAssertLessThanOrEqual(line.count, 46, "\(drill.id): \(line)")
            }
        }
    }

    func testPackValidation() {
        let five = Array(pool.prefix(5))
        XCTAssertTrue(DailyPack(dayIndex: 4, date: "2026-12-04", drills: five).isValid)
        XCTAssertFalse(DailyPack(dayIndex: 4, date: "2026-12-04", drills: Array(pool.prefix(4))).isValid)
        XCTAssertFalse(DailyPack(dayIndex: 4, date: "2026-12-04", drills: Array(five.dropLast()) + [five[0]]).isValid)
    }
}

@MainActor
final class AppModelTests: XCTestCase {
    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("veto-test-\(UUID().uuidString).json")
    }

    func testAnswerPersistsAndMovesScore() {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(bundle: Bundle(for: AppModel.self), fileURL: url)
        model.finishOnboarding(tracks: [.finance])
        let drill = model.dailyDrills()[0]
        let line = drill.flawLine
        let answer = model.answer(drill, mode: .daily, dayIndex: model.todayIndex,
                                  decision: drill.isFlawed ? .veto : .trust, selectedLine: line, confidence: 80)
        XCTAssertTrue(answer.outcome.isCorrectCall)
        XCTAssertEqual(model.data.score, Scoring.startScore + answer.points)
        XCTAssertEqual(model.todayAnswers.count, 1)

        let reloaded = AppModel(bundle: Bundle(for: AppModel.self), fileURL: url)
        XCTAssertEqual(reloaded.data.answers.count, 1)
        XCTAssertEqual(reloaded.data.score, model.data.score)
        XCTAssertEqual(reloaded.data.tracks, [.finance])
        XCTAssertTrue(reloaded.data.onboarded)
    }

    func testFiveAnswersCompleteTheDay() {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(bundle: Bundle(for: AppModel.self), fileURL: url)
        for drill in model.dailyDrills() {
            model.answer(drill, mode: .daily, dayIndex: model.todayIndex, decision: .trust, selectedLine: nil, confidence: 50)
        }
        XCTAssertTrue(model.todayDone)
        XCTAssertEqual(model.streak, 1)
    }

    func testPracticeAimsAtFocus() {
        let model = AppModel(bundle: Bundle(for: AppModel.self), fileURL: tempURL())
        let drills = model.practiceDrills(focus: .yesMan, count: 8)
        XCTAssertEqual(drills.count, 8)
        let yesMan = model.pool.filter { $0.flawType == .yesMan }.count
        XCTAssertEqual(drills.filter { $0.flawType == .yesMan }.count, min(yesMan, 8))
    }

    func testResetKeepsTracks() {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(bundle: Bundle(for: AppModel.self), fileURL: url)
        model.finishOnboarding(tracks: [.code, .contracts])
        model.answer(model.dailyDrills()[0], mode: .daily, dayIndex: model.todayIndex, decision: .trust, selectedLine: nil, confidence: 100)
        model.resetProgress()
        XCTAssertEqual(model.data.score, Scoring.startScore)
        XCTAssertTrue(model.data.answers.isEmpty)
        XCTAssertEqual(model.data.tracks, [.code, .contracts])
    }
}
