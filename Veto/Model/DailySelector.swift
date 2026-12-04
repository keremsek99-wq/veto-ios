import Foundation

/// SplitMix64. Fixed algorithm, so every device picks the same Daily VETO.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum DailySelector {
    static let cardsPerDay = 5
    static let flawedPerDay = 4

    /// Daily VETO #1 is 01.12.2026 in the user's own calendar day.
    static func dayIndex(for date: Date, calendar: Calendar = .current) -> Int {
        var components = DateComponents()
        components.year = 2026
        components.month = 12
        components.day = 1
        guard let epoch = calendar.date(from: components) else { return 1 }
        let start = calendar.startOfDay(for: epoch)
        let day = calendar.startOfDay(for: date)
        return (calendar.dateComponents([.day], from: start, to: day).day ?? 0) + 1
    }

    static func dateKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Fisher–Yates with our own generator, independent of the standard library's shuffle.
    static func stableShuffle<T>(_ items: [T], seed: UInt64) -> [T] {
        var array = items
        guard array.count > 1 else { return array }
        var rng = SeededGenerator(seed: seed)
        for i in stride(from: array.count - 1, to: 0, by: -1) {
            let j = Int(rng.next() % UInt64(i + 1))
            array.swapAt(i, j)
        }
        return array
    }

    /// Four flawed cards and one clean card. The flawed cards walk through a fixed
    /// permutation, so no card repeats until the pool is used up.
    static func drills(from pool: [Drill], dayIndex: Int) -> [Drill] {
        let flawed = pool.filter(\.isFlawed).sorted { $0.id < $1.id }
        let clean = pool.filter { !$0.isFlawed }.sorted { $0.id < $1.id }
        guard flawed.count >= flawedPerDay, !clean.isEmpty else {
            return Array(pool.prefix(cardsPerDay))
        }
        let flawedOrder = stableShuffle(flawed, seed: 0x5645_544F)
        let cleanOrder = stableShuffle(clean, seed: 0x434C_4541)
        let d = max(dayIndex, 1) - 1
        var picks = (0..<flawedPerDay).map { flawedOrder[(d * flawedPerDay + $0) % flawedOrder.count] }
        var dayRng = SeededGenerator(seed: UInt64(d) &* 7919 &+ 17)
        let slot = Int(dayRng.next() % UInt64(picks.count + 1))
        picks.insert(cleanOrder[d % cleanOrder.count], at: slot)
        return picks
    }
}
