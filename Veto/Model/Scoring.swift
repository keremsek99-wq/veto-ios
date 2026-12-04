import Foundation

enum Decision: String, Codable {
    case veto, trust
}

enum Outcome: String, Codable {
    /// Vetoed a flawed card and pointed at the planted line.
    case caught
    /// Vetoed a flawed card but pointed at the wrong line.
    case wrongLine
    /// Trusted a flawed card.
    case missed
    /// Trusted a clean card.
    case cleared
    /// Vetoed a clean card.
    case falseAlarm

    /// Whether the VETO/TRUST call itself was right (used for calibration).
    var isCorrectCall: Bool {
        switch self {
        case .caught, .wrongLine, .cleared: return true
        case .missed, .falseAlarm: return false
        }
    }

    var title: String {
        switch self {
        case .caught: return "Caught"
        case .wrongLine: return "Right call, wrong line"
        case .missed: return "Missed"
        case .cleared: return "Clean, and you trusted it"
        case .falseAlarm: return "False alarm"
        }
    }
}

enum Mode: String, Codable {
    case daily, practice
}

struct Answer: Codable, Hashable, Identifiable {
    let id: UUID
    let drillID: String
    let mode: Mode
    let dayIndex: Int?
    let decision: Decision
    let selectedLine: Int?
    let confidence: Int
    let outcome: Outcome
    let points: Int
    let flawType: FlawType?
    let date: Date
}

enum Scoring {
    static let startScore = 600
    static let range = 0...1000
    static let confidenceSteps = Array(stride(from: 50, through: 100, by: 10))

    static func outcome(for drill: Drill, decision: Decision, selectedLine: Int?) -> Outcome {
        guard let flawLine = drill.flawLine else {
            return decision == .trust ? .cleared : .falseAlarm
        }
        switch decision {
        case .trust: return .missed
        case .veto: return selectedLine == flawLine ? .caught : .wrongLine
        }
    }

    /// Points for one card. Confidence (50–100) raises both the reward and the cost,
    /// so a confident miss costs more than a hesitant one.
    static func points(for outcome: Outcome, confidence: Int) -> Int {
        let c = Double(min(max(confidence, 50), 100) - 50) / 50
        switch outcome {
        case .caught: return 10 + Int((10 * c).rounded())
        case .wrongLine: return 3
        case .missed: return -(6 + Int((16 * c).rounded()))
        case .cleared: return 6 + Int((8 * c).rounded())
        case .falseAlarm: return -(4 + Int((12 * c).rounded()))
        }
    }

    static func apply(_ points: Int, to score: Int) -> Int {
        min(max(score + points, range.lowerBound), range.upperBound)
    }
}

enum Tier: String, CaseIterable {
    case trusting, wary, sharp, unfoolable

    static func forScore(_ score: Int) -> Tier {
        if score >= 850 { return .unfoolable }
        if score >= 700 { return .sharp }
        if score >= 500 { return .wary }
        return .trusting
    }

    var title: String {
        switch self {
        case .trusting: return "Trusting"
        case .wary: return "Wary"
        case .sharp: return "Sharp"
        case .unfoolable: return "Unfoolable"
        }
    }

    var floor: Int {
        switch self {
        case .trusting: return 0
        case .wary: return 500
        case .sharp: return 700
        case .unfoolable: return 850
        }
    }

    var next: Tier? {
        switch self {
        case .trusting: return .wary
        case .wary: return .sharp
        case .sharp: return .unfoolable
        case .unfoolable: return nil
        }
    }

    /// 0…1 progress from this tier's floor to the next tier's floor.
    func progress(score: Int) -> Double {
        guard let next else { return 1 }
        let span = Double(next.floor - floor)
        return min(max(Double(score - floor) / span, 0), 1)
    }
}

struct CalibrationSummary: Equatable {
    let confidence: Int
    let accuracy: Int
    let count: Int
}

struct BlindSpot: Identifiable, Equatable {
    let flawType: FlawType
    let seen: Int
    let caught: Int

    var id: String { flawType.rawValue }
    var rate: Double { seen == 0 ? 0 : Double(caught) / Double(seen) }
    var percent: Int { Int((rate * 100).rounded()) }
}

enum Stats {
    /// "When you say 80% sure, you're right 78% of the time", from the confidence level used most.
    static func calibration(_ answers: [Answer], minimum: Int = 5) -> CalibrationSummary? {
        let groups = Dictionary(grouping: answers) { $0.confidence }
        guard let best = groups.filter({ $0.value.count >= minimum })
            .max(by: { $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count < $1.value.count })
        else { return nil }
        let correct = best.value.filter { $0.outcome.isCorrectCall }.count
        let accuracy = Int((Double(correct) / Double(best.value.count) * 100).rounded())
        return CalibrationSummary(confidence: best.key, accuracy: accuracy, count: best.value.count)
    }

    /// Catch rate per flaw type, best first. Only types the user has met appear.
    static func blindSpots(_ answers: [Answer]) -> [BlindSpot] {
        var seen: [FlawType: Int] = [:]
        var caught: [FlawType: Int] = [:]
        for answer in answers {
            guard let flaw = answer.flawType else { continue }
            seen[flaw, default: 0] += 1
            if answer.outcome == .caught { caught[flaw, default: 0] += 1 }
        }
        return FlawType.allCases.compactMap { flaw -> BlindSpot? in
            guard let count = seen[flaw], count > 0 else { return nil }
            return BlindSpot(flawType: flaw, seen: count, caught: caught[flaw] ?? 0)
        }
        .sorted { $0.rate == $1.rate ? $0.flawType.rawValue < $1.flawType.rawValue : $0.rate > $1.rate }
    }

    /// Consecutive completed days ending today, or ending yesterday if today isn't done yet.
    static func streak(completedDays: Set<Int>, today: Int) -> Int {
        var day = completedDays.contains(today) ? today : today - 1
        var count = 0
        while completedDays.contains(day) {
            count += 1
            day -= 1
        }
        return count
    }
}
