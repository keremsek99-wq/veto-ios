import SwiftUI

struct ScoreView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var pro: ProEntitlement
    @State private var showPaywall = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Score")
                    .font(Theme.display(28, .bold, relativeTo: .largeTitle))
                    .foregroundStyle(Theme.ink)
                    .frame(minHeight: 44)
                scoreCard
                statsRow
                blindSpotsSection
                calibrationSection
                historySection
                tierLadder
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(Theme.surface0.ignoresSafeArea())
        .sheet(isPresented: $showPaywall) {
            PaywallView(onDone: { showPaywall = false })
                .environmentObject(model)
                .environmentObject(pro)
        }
    }

    // MARK: Score

    private var scoreCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Tag(text: "Veto Score")
                Spacer()
                TierPill(tier: model.tier)
            }
            Text("\(model.data.score)")
                .font(Theme.display(76, .black, relativeTo: .largeTitle))
                .foregroundStyle(Theme.ink)
                .padding(.top, 6)
                .accessibilityLabel("Veto Score \(model.data.score)")
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.surface200)
                    Capsule().fill(Theme.veto)
                        .frame(width: max(8, proxy.size.width * model.tier.progress(score: model.data.score)))
                }
            }
            .frame(height: 8)
            .padding(.top, 10)
            .accessibilityHidden(true)
            Text(nextTierLine)
                .font(Theme.text(14))
                .foregroundStyle(Theme.inkMuted)
                .padding(.top, 10)
        }
        .vetoCard(lifted: true)
    }

    private var nextTierLine: String {
        guard let next = model.tier.next else { return "Top tier. Keep it there." }
        return "\(next.floor - model.data.score) points to \(next.title)."
    }

    private var statsRow: some View {
        HStack(spacing: 12) {
            stat("Streak", "\(model.streak)")
            stat("Days", "\(model.completedDays.count)")
            stat("Cards", "\(model.data.answers.count)")
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Tag(text: title)
            Text(value)
                .font(Theme.display(22, .bold, relativeTo: .title2))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .vetoPanel()
    }

    // MARK: Blind spots

    private var blindSpotsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Blind spots", detail: "Catch rate by flaw type")
            let spots = model.blindSpots
            if spots.isEmpty {
                emptyLine("Play a few cards and your weakest flaw types show up here.")
            } else if pro.isPro {
                ForEach(Array(spots.reversed())) { spot in BlindSpotRow(spot: spot) }
            } else {
                if let weakest = spots.last { BlindSpotRow(spot: weakest) }
                lockedRows(count: min(3, max(spots.count - 1, 1)), text: "See every flaw type and drill the weakest with Pro.")
            }
        }
    }

    // MARK: Calibration

    private var calibrationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Calibration", detail: "Are your bets honest?")
            if !pro.isPro {
                lockedRows(count: 1, text: "Pro shows how often you're right at each level of sure.")
            } else if let calibration = model.calibration {
                VStack(alignment: .leading, spacing: 8) {
                    Text("When you say \(calibration.confidence)% sure, you're right \(calibration.accuracy)% of the time.")
                        .font(Theme.verdict(24))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(calibrationAdvice(calibration))
                        .font(Theme.text(14))
                        .foregroundStyle(Theme.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("From \(calibration.count) cards at that bet.")
                        .font(Theme.mono(12))
                        .foregroundStyle(Theme.inkFaint)
                }
                .vetoPanel()
            } else {
                emptyLine("Needs at least five cards at the same bet.")
            }
        }
    }

    private func calibrationAdvice(_ c: CalibrationSummary) -> String {
        let gap = c.accuracy - c.confidence
        if gap <= -10 { return "You bet higher than you're right. Lower the bet when you're unsure; confident misses cost the most." }
        if gap >= 10 { return "You're right more often than you claim. Bet higher and earn more for it." }
        return "Your bets match your hit rate. That is the hard part."
    }

    // MARK: History

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Last 14 days", detail: "Right calls per day")
            if pro.isPro {
                HistoryBars(values: lastFourteen)
                    .vetoPanel()
            } else {
                lockedRows(count: 1, text: "Pro keeps your full history.")
            }
        }
    }

    private var lastFourteen: [Int?] {
        let today = model.todayIndex
        return (0..<14).reversed().map { offset -> Int? in
            let day = today - offset
            let answers = model.answers(forDay: day)
            guard !answers.isEmpty else { return nil }
            return answers.filter { $0.outcome.isCorrectCall }.count
        }
    }

    // MARK: Tiers

    private var tierLadder: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Tiers", detail: "Everyone starts at 600")
            VStack(spacing: 0) {
                ForEach(Array(Tier.allCases.reversed()), id: \.self) { tier in
                    HStack {
                        Text(tier.title)
                            .font(Theme.text(15, weight: tier == model.tier ? .bold : .regular))
                            .foregroundStyle(tier == model.tier ? Theme.veto : Theme.ink)
                        Spacer()
                        Text(tier.next.map { "\(tier.floor)–\($0.floor - 1)" } ?? "\(tier.floor)+")
                            .font(Theme.mono(13))
                            .foregroundStyle(Theme.inkMuted)
                    }
                    .padding(.vertical, 10)
                    if tier != .trusting { Divider().overlay(Theme.line) }
                }
            }
            .vetoPanel()
        }
    }

    // MARK: Helpers

    private func sectionHeader(_ title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.display(18, .semibold, relativeTo: .headline))
                .foregroundStyle(Theme.ink)
            Spacer()
            Text(detail)
                .font(Theme.text(13))
                .foregroundStyle(Theme.inkFaint)
        }
        .padding(.top, 8)
    }

    private func emptyLine(_ text: String) -> some View {
        Text(text)
            .font(Theme.text(15))
            .foregroundStyle(Theme.inkMuted)
            .vetoPanel()
    }

    private func lockedRows(count: Int, text: String) -> some View {
        Button { showPaywall = true } label: {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(0..<count, id: \.self) { i in
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 4).fill(Theme.surface200).frame(width: CGFloat(110 - i * 18), height: 12)
                        Spacer()
                        RoundedRectangle(cornerRadius: 4).fill(Theme.surface200).frame(width: 44, height: 12)
                    }
                }
                HStack(alignment: .center, spacing: 10) {
                    Text(text)
                        .font(Theme.text(14))
                        .foregroundStyle(Theme.inkMuted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    LockBadge()
                }
            }
            .vetoPanel()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(text) Opens VETO Pro.")
    }
}

struct BlindSpotRow: View {
    let spot: BlindSpot

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(spot.flawType.title)
                    .font(Theme.text(16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("\(spot.percent)%")
                    .font(Theme.mono(15, bold: true))
                    .foregroundStyle(spot.rate < 0.6 ? Theme.veto : Theme.ink)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.surface200)
                    Capsule().fill(spot.rate < 0.6 ? Theme.veto : Theme.trust)
                        .frame(width: max(6, proxy.size.width * spot.rate))
                }
            }
            .frame(height: 6)
            Text("\(spot.caught) of \(spot.seen) caught · \(spot.flawType.definition)")
                .font(Theme.text(13))
                .foregroundStyle(Theme.inkFaint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .vetoPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(spot.flawType.title): \(spot.percent) percent caught, \(spot.caught) of \(spot.seen)")
    }
}

/// Fourteen thin bars, 0–5 right calls; days not played are outlined.
struct HistoryBars: View {
    let values: [Int?]

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(values.enumerated()), id: \.offset) { _, value in
                VStack {
                    Spacer(minLength: 0)
                    if let value {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(value >= 4 ? Theme.veto : Theme.miss)
                            .frame(height: max(4, CGFloat(value) / 5 * 64))
                    } else {
                        RoundedRectangle(cornerRadius: 3)
                            .strokeBorder(Theme.controlBorder, lineWidth: 1)
                            .frame(height: 4)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 64)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Played \(values.compactMap { $0 }.count) of the last 14 days")
    }
}
