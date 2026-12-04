import Foundation

/// The kind of work a drill imitates. Users pick the tracks they review in real life.
enum Track: String, Codable, CaseIterable, Identifiable, Hashable {
    case finance, code, marketing, operations, contracts, everyday

    var id: String { rawValue }

    var title: String {
        switch self {
        case .finance: return "Finance"
        case .code: return "Code"
        case .marketing: return "Marketing"
        case .operations: return "Operations"
        case .contracts: return "Contracts"
        case .everyday: return "Everyday"
        }
    }

    var subtitle: String {
        switch self {
        case .finance: return "Memos, sheets, forecasts"
        case .code: return "Diffs, pull requests"
        case .marketing: return "Claims, copy, briefs"
        case .operations: return "Agent logs, orders"
        case .contracts: return "Clauses, terms, dates"
        case .everyday: return "Emails, travel agents"
        }
    }

    /// SF Symbol name.
    var symbol: String {
        switch self {
        case .finance: return "chart.bar"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .marketing: return "megaphone"
        case .operations: return "shippingbox"
        case .contracts: return "doc.text"
        case .everyday: return "envelope"
        }
    }
}

/// The eight planted-flaw types. Names match the VETO brand kit exactly.
enum FlawType: String, Codable, CaseIterable, Identifiable, Hashable {
    case phantomSource = "phantom_source"
    case unitSlip = "unit_slip"
    case silentOverreach = "silent_overreach"
    case offByOne = "off_by_one"
    case yesMan = "yes_man"
    case numberDrift = "number_drift"
    case scopeCreep = "scope_creep"
    case confidentGap = "confident_gap"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .phantomSource: return "Phantom source"
        case .unitSlip: return "Unit slip"
        case .silentOverreach: return "Silent overreach"
        case .offByOne: return "Off-by-one"
        case .yesMan: return "Yes-man"
        case .numberDrift: return "Number drift"
        case .scopeCreep: return "Scope creep"
        case .confidentGap: return "Confident gap"
        }
    }

    var definition: String {
        switch self {
        case .phantomSource: return "A source, law or API that doesn't exist."
        case .unitSlip: return "Currency, unit or period quietly changes."
        case .silentOverreach: return "An agent acts beyond what it was asked."
        case .offByOne: return "A date, count or range is one step off."
        case .yesMan: return "Agrees with a wrong premise."
        case .numberDrift: return "A summary contradicts its own numbers."
        case .scopeCreep: return "Answers a question nobody asked."
        case .confidentGap: return "The conclusion skips a step."
        }
    }
}

/// One piece of AI-made work. A flawed drill has exactly one planted flaw at `flawLine`;
/// a clean drill has none, and the right call on it is TRUST.
struct Drill: Codable, Identifiable, Hashable {
    let id: String
    let track: Track
    let source: String
    let lines: [String]
    let flawLine: Int?
    let flawType: FlawType?
    let headline: String
    let explanation: String

    var isFlawed: Bool { flawLine != nil }

    /// Structural check used for bundled and downloaded content.
    var isValid: Bool {
        guard !id.isEmpty, (3...6).contains(lines.count), !headline.isEmpty, !explanation.isEmpty else { return false }
        if let flawLine {
            return flawType != nil && lines.indices.contains(flawLine)
        }
        return flawType == nil
    }
}

struct DrillFile: Codable {
    let version: Int
    let drills: [Drill]
}

/// A day's five cards, published by the content pipeline to GitHub Pages.
struct DailyPack: Codable, Equatable {
    let dayIndex: Int
    let date: String
    let drills: [Drill]

    var isValid: Bool {
        drills.count == DailySelector.cardsPerDay
            && drills.allSatisfy(\.isValid)
            && Set(drills.map(\.id)).count == drills.count
    }
}

/// docs/packs/index.json: the dates that have a published pack.
struct PackIndex: Codable {
    let dates: [String]
}
