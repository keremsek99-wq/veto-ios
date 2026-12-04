import Foundation
import SwiftUI

struct ProgressData: Codable, Equatable {
    var answers: [Answer] = []
    var score: Int = Scoring.startScore
    var tracks: [Track] = []
    var onboarded = false
}

/// Screens the CI screenshot step can open directly (DEBUG only, via `-screen`).
enum LaunchScreen: String {
    case onboarding, paywall, today, drill, reveal, result, score, practice, you
}

enum AppTab: Hashable {
    case today, practice, score, you
}

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var data: ProgressData
    @Published private(set) var pool: [Drill]
    @Published private(set) var todayPack: DailyPack?
    @Published private(set) var launchScreen: LaunchScreen?
    /// Past daily packs kept on device; they widen the practice pool by five cards a day.
    @Published private(set) var cachedPacks: [DailyPack] = []

    private let fileURL: URL
    private let calendar: Calendar
    private var persists = true

    init(bundle: Bundle = .main, fileURL: URL? = nil, calendar: Calendar = .current) {
        self.calendar = calendar
        self.fileURL = fileURL ?? AppModel.defaultFileURL()
        self.pool = AppModel.loadBundledPool(bundle: bundle)
        self.data = AppModel.load(from: self.fileURL) ?? ProgressData()
        self.cachedPacks = AppModel.loadCachedPacks(in: self.fileURL.deletingLastPathComponent().appendingPathComponent("packs"))
        #if DEBUG
        applyLaunchArguments()
        #endif
    }

    // MARK: Day

    var todayIndex: Int { DailySelector.dayIndex(for: Date(), calendar: calendar) }

    /// The day's five: its published pack when there is one, unless the user already
    /// started that day on the bundled set (then the bundled set, so answers line up).
    func dailyDrills(dayIndex: Int? = nil) -> [Drill] {
        let day = dayIndex ?? todayIndex
        let pack = (todayPack?.dayIndex == day ? todayPack : nil) ?? cachedPacks.first { $0.dayIndex == day }
        if let pack {
            let answered = Set(answers(forDay: day).map(\.drillID))
            if answered.isEmpty || !answered.isDisjoint(with: pack.drills.map(\.id)) { return pack.drills }
        }
        return DailySelector.drills(from: pool, dayIndex: day)
    }

    func answers(forDay day: Int) -> [Answer] {
        data.answers.filter { $0.mode == .daily && $0.dayIndex == day }
    }

    var todayAnswers: [Answer] { answers(forDay: todayIndex) }
    var todayDone: Bool { todayAnswers.count >= DailySelector.cardsPerDay }
    var todayPoints: Int { todayAnswers.reduce(0) { $0 + $1.points } }

    var completedDays: Set<Int> {
        let daily = data.answers.filter { $0.mode == .daily && $0.dayIndex != nil }
        let byDay = Dictionary(grouping: daily) { $0.dayIndex ?? 0 }
        return Set(byDay.filter { $0.value.count >= DailySelector.cardsPerDay }.keys)
    }

    var streak: Int { Stats.streak(completedDays: completedDays, today: todayIndex) }
    var tier: Tier { Tier.forScore(data.score) }
    var blindSpots: [BlindSpot] { Stats.blindSpots(data.answers) }
    var calibration: CalibrationSummary? { Stats.calibration(data.answers) }

    /// Weakest types first; types never met count as weakest so practice reaches them.
    var weakestFlawTypes: [FlawType] {
        let spots = Dictionary(uniqueKeysWithValues: blindSpots.map { ($0.flawType, $0.rate) })
        return FlawType.allCases.sorted { (spots[$0] ?? -1) < (spots[$1] ?? -1) }
    }

    // MARK: Answering

    @discardableResult
    func answer(_ drill: Drill, mode: Mode, dayIndex: Int?, decision: Decision, selectedLine: Int?, confidence: Int) -> Answer {
        let outcome = Scoring.outcome(for: drill, decision: decision, selectedLine: selectedLine)
        let points = Scoring.points(for: outcome, confidence: confidence)
        let answer = Answer(
            id: UUID(), drillID: drill.id, mode: mode, dayIndex: dayIndex, decision: decision,
            selectedLine: selectedLine, confidence: confidence, outcome: outcome, points: points,
            flawType: drill.flawType, date: Date()
        )
        data.answers.append(answer)
        data.score = Scoring.apply(points, to: data.score)
        save()
        return answer
    }

    // MARK: Practice

    /// Bundled pool plus cards from past days' packs (never today's, so practice can't spoil the daily).
    var practicePool: [Drill] {
        let today = todayIndex
        let extra = cachedPacks.filter { $0.dayIndex < today }.flatMap(\.drills)
        var seen = Set(pool.map(\.id))
        return pool + extra.filter { seen.insert($0.id).inserted }
    }

    func practiceDrills(focus: FlawType? = nil, track: Track? = nil, count: Int = 8) -> [Drill] {
        let all = practicePool
        let tracks: Set<Track> = track.map { [$0] } ?? (data.tracks.isEmpty ? Set(Track.allCases) : Set(data.tracks))
        let recent = Set(data.answers.suffix(60).map(\.drillID))
        var candidates = all.filter { tracks.contains($0.track) }
        if let focus {
            let matching = all.filter { $0.flawType == focus }
            candidates = matching + candidates.filter { $0.flawType != focus }
        }
        let fresh = candidates.filter { !recent.contains($0.id) }
        let source = fresh.count >= count ? fresh : candidates
        let rank = Dictionary(uniqueKeysWithValues: weakestFlawTypes.enumerated().map { ($1, $0) })
        let ordered = source.shuffled().sorted { a, b in
            if let focus, (a.flawType == focus) != (b.flawType == focus) { return a.flawType == focus }
            return (a.flawType.flatMap { rank[$0] } ?? 4) < (b.flawType.flatMap { rank[$0] } ?? 4)
        }
        var picks: [Drill] = []
        var seen = Set<String>()
        for drill in ordered where !seen.contains(drill.id) {
            picks.append(drill)
            seen.insert(drill.id)
            if picks.count == count { break }
        }
        return picks.shuffled()
    }

    // MARK: Settings

    func finishOnboarding(tracks: [Track]) {
        data.tracks = tracks
        data.onboarded = true
        save()
    }

    func setTracks(_ tracks: [Track]) {
        data.tracks = tracks
        save()
    }

    func resetProgress() {
        let tracks = data.tracks
        data = ProgressData(answers: [], score: Scoring.startScore, tracks: tracks, onboarded: true)
        save()
    }

    /// The tab the CI screenshot step asked for, if any.
    var launchTab: AppTab? {
        switch launchScreen {
        case .score: return .score
        case .practice: return .practice
        case .you: return .you
        default: return nil
        }
    }

    private var overlayTaken = false

    /// The sheet or session the CI screenshot step asked for. Returns it once.
    func takeLaunchOverlay() -> LaunchScreen? {
        guard !overlayTaken else { return nil }
        overlayTaken = true
        switch launchScreen {
        case .paywall, .drill, .reveal, .result: return launchScreen
        default: return nil
        }
    }

    // MARK: Remote pack

    func refreshTodayPack() async {
        let key = DailySelector.dateKey(for: Date(), calendar: calendar)
        if let pack = await fetchPack(dateKey: key), pack.dayIndex == todayIndex {
            cache(pack)
            // Never swap the cards under a user who already started today's set.
            if todayAnswers.isEmpty { todayPack = pack }
        }
        await backfillPacks(before: key)
    }

    /// Downloads up to 30 recent past packs listed in packs/index.json that aren't cached yet.
    private func backfillPacks(before todayKey: String) async {
        var request = URLRequest(url: AppConfig.packIndexURL)
        request.timeoutInterval = 8
        request.cachePolicy = .reloadRevalidatingCacheData
        guard let result = try? await URLSession.shared.data(for: request),
              (result.1 as? HTTPURLResponse)?.statusCode == 200,
              let index = try? JSONDecoder().decode(PackIndex.self, from: result.0)
        else { return }
        let cached = Set(cachedPacks.map(\.date))
        let wanted = index.dates.filter { $0 < todayKey && !cached.contains($0) }.sorted().suffix(30)
        for key in wanted {
            if let pack = await fetchPack(dateKey: key) { cache(pack) }
        }
    }

    private func fetchPack(dateKey: String) async -> DailyPack? {
        var request = URLRequest(url: AppConfig.packURL(for: dateKey))
        request.timeoutInterval = 8
        request.cachePolicy = .reloadRevalidatingCacheData
        do {
            let (body, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            let pack = try JSONDecoder().decode(DailyPack.self, from: body)
            return pack.isValid && pack.date == dateKey ? pack : nil
        } catch {
            // Offline or no pack yet: the bundled pool covers the day.
            return nil
        }
    }

    private var packsDirectory: URL { fileURL.deletingLastPathComponent().appendingPathComponent("packs") }

    private func cache(_ pack: DailyPack) {
        if !cachedPacks.contains(where: { $0.date == pack.date }) {
            cachedPacks.append(pack)
            cachedPacks.sort { $0.dayIndex < $1.dayIndex }
        }
        guard persists else { return }
        do {
            try FileManager.default.createDirectory(at: packsDirectory, withIntermediateDirectories: true)
            try JSONEncoder().encode(pack).write(to: packsDirectory.appendingPathComponent("\(pack.date).json"), options: .atomic)
        } catch {
            // Caching is a convenience; the pack is still in memory for this session.
        }
    }

    private static func loadCachedPacks(in directory: URL) -> [DailyPack] {
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return [] }
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap { url in (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(DailyPack.self, from: $0) } }
            .filter(\.isValid)
            .sorted { $0.dayIndex < $1.dayIndex }
    }

    // MARK: Persistence

    private func save() {
        guard persists else { return }
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let body = try encoder.encode(data)
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try body.write(to: fileURL, options: .atomic)
        } catch {
            // A failed write keeps the in-memory state; the next answer tries again.
        }
    }

    private static func load(from url: URL) -> ProgressData? {
        guard let body = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(ProgressData.self, from: body)
    }

    private static func defaultFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("veto-progress.json")
    }

    nonisolated static func loadBundledPool(bundle: Bundle) -> [Drill] {
        guard let url = bundle.url(forResource: "drills", withExtension: "json"),
              let body = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(DrillFile.self, from: body)
        else { return [] }
        return file.drills.filter(\.isValid)
    }

    // MARK: DEBUG seeding for CI screenshots

    #if DEBUG
    private func applyLaunchArguments() {
        let defaults = UserDefaults.standard
        if let raw = defaults.string(forKey: "screen") {
            launchScreen = LaunchScreen(rawValue: raw)
        }
        guard let seed = defaults.string(forKey: "seedState") else { return }
        persists = false
        switch seed {
        case "empty":
            data = ProgressData()
        case "sample", "sampleDone":
            data = sampleData(includeToday: seed == "sampleDone")
        default:
            break
        }
    }

    private func sampleData(includeToday: Bool) -> ProgressData {
        // Starts low so the seeded history lands in a believable mid tier, not at the cap.
        var result = ProgressData(answers: [], score: 340, tracks: [.finance, .operations], onboarded: true)
        let today = todayIndex
        let lastDay = includeToday ? today : today - 1
        let start = max(1, lastDay - 22)
        for day in start...lastDay {
            for (i, drill) in DailySelector.drills(from: pool, dayIndex: day).enumerated() {
                // Mostly right, a recurring weakness on yes-man and an occasional slip.
                let slip = drill.flawType == .yesMan ? (day % 3 != 0) : ((day + i) % 7 == 0)
                let decision: Decision = drill.isFlawed ? (slip ? .trust : .veto) : (slip ? .veto : .trust)
                let line = decision == .veto ? (drill.flawLine ?? 0) : nil
                let confidence = [70, 80, 80, 90, 60][i % 5]
                let outcome = Scoring.outcome(for: drill, decision: decision, selectedLine: line)
                let points = Scoring.points(for: outcome, confidence: confidence)
                let date = calendar.date(byAdding: .day, value: day - today, to: Date()) ?? Date()
                result.answers.append(Answer(
                    id: UUID(), drillID: drill.id, mode: .daily, dayIndex: day, decision: decision,
                    selectedLine: line, confidence: confidence, outcome: outcome, points: points,
                    flawType: drill.flawType, date: date
                ))
                result.score = Scoring.apply(points, to: result.score)
            }
        }
        // A few weeks of practice rounds so blind spots and calibration have data.
        for (i, drill) in pool.enumerated() where i < 40 {
            let slip: Bool
            switch drill.flawType {
            case .yesMan: slip = i % 3 != 0
            case .phantomSource: slip = i % 2 == 0
            default: slip = i % 6 == 0
            }
            let decision: Decision = drill.isFlawed ? (slip ? .trust : .veto) : (slip ? .veto : .trust)
            let line = decision == .veto ? (drill.flawLine ?? 0) : nil
            let confidence = [80, 70, 90, 80, 60][i % 5]
            let outcome = Scoring.outcome(for: drill, decision: decision, selectedLine: line)
            let points = Scoring.points(for: outcome, confidence: confidence)
            result.answers.append(Answer(
                id: UUID(), drillID: drill.id, mode: .practice, dayIndex: nil, decision: decision,
                selectedLine: line, confidence: confidence, outcome: outcome, points: points,
                flawType: drill.flawType, date: Date().addingTimeInterval(-Double(40 - i) * 43_200)
            ))
            result.score = Scoring.apply(points, to: result.score)
        }
        return result
    }
    #endif
}
