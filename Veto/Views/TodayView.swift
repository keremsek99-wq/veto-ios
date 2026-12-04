import SwiftUI

struct TodayView: View {
    let openScore: () -> Void

    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var pro: ProEntitlement
    @State private var session: SessionRequest?
    @State private var resultDay: ResultRequest?
    @State private var showPaywall = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                hero
                scorePanel
                if !pro.isPro { proRow }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(Theme.surface0.ignoresSafeArea())
        .fullScreenCover(item: $session) { request in
            DrillSessionView(request: request) { session = nil }
                .environmentObject(model)
                .environmentObject(pro)
        }
        .fullScreenCover(item: $resultDay) { request in
            DayResultView(dayIndex: request.dayIndex, onClose: { resultDay = nil })
                .environmentObject(model)
                .environmentObject(pro)
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView(onDone: { showPaywall = false })
                .environmentObject(model)
                .environmentObject(pro)
        }
        .task { await openLaunchOverlay() }
    }

    // MARK: Sections

    private var header: some View {
        HStack(alignment: .center) {
            Wordmark(size: 22)
            Spacer()
            if model.streak > 0 {
                Label("\(model.streak)", systemImage: "flame.fill")
                    .font(Theme.mono(14, bold: true))
                    .foregroundStyle(Theme.veto)
                    .accessibilityLabel("\(model.streak) day streak")
            }
        }
        .frame(minHeight: 44)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Tag(text: "Daily VETO #\(model.todayIndex)", color: Theme.veto)
                Spacer()
                Text(Date.now.formatted(.dateTime.day().month(.abbreviated)))
                    .font(Theme.mono(13))
                    .foregroundStyle(Theme.inkFaint)
            }
            Text(model.todayDone ? "Today's five are done." : "Five cards. Find the planted flaws.")
                .font(Theme.display(26, .semibold, relativeTo: .title))
                .foregroundStyle(Theme.ink)
                .padding(.top, 12)
                .fixedSize(horizontal: false, vertical: true)
            Text(model.todayDone ? doneLine : "Most hide one flaw. Some are clean. About four minutes.")
                .font(Theme.text(16))
                .foregroundStyle(Theme.inkMuted)
                .padding(.top, 8)
                .fixedSize(horizontal: false, vertical: true)
            ResultSquares(outcomes: todayOutcomes, size: 44)
                .padding(.top, 20)
            Group {
                if model.todayDone {
                    Button("See today's result") { resultDay = ResultRequest(dayIndex: model.todayIndex) }
                        .buttonStyle(VetoButtonStyle(kind: .secondary))
                    NextCountdown()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 10)
                } else {
                    Button(model.todayAnswers.isEmpty ? "Start today's five" : "Continue · \(model.todayAnswers.count + 1) of 5") {
                        startDaily()
                    }
                    .buttonStyle(VetoButtonStyle(kind: .veto))
                }
            }
            .padding(.top, 22)
        }
        .vetoCard(lifted: true)
    }

    private var scorePanel: some View {
        Button(action: openScore) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Tag(text: "Veto Score")
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(model.data.score)")
                            .font(Theme.display(34, .bold, relativeTo: .largeTitle))
                            .foregroundStyle(Theme.ink)
                        if let delta = recentDelta {
                            Text("\(delta.points.signedPoints) \(delta.label)")
                                .font(Theme.mono(13, bold: true))
                                .foregroundStyle(delta.points >= 0 ? Theme.veto : Theme.inkMuted)
                        }
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    TierPill(tier: model.tier)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                }
            }
            .vetoPanel()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Veto Score \(model.data.score), \(model.tier.title). Open score.")
    }

    private var proRow: some View {
        Button { showPaywall = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.trust)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Want more than five?")
                        .font(Theme.text(16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("Pro adds practice aimed at your blind spots.")
                        .font(Theme.text(14))
                        .foregroundStyle(Theme.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                LockBadge()
            }
            .vetoPanel()
        }
        .buttonStyle(.plain)
    }

    // MARK: Data

    private var todayOutcomes: [Outcome?] {
        let drills = model.dailyDrills()
        let byID = Dictionary(model.todayAnswers.map { ($0.drillID, $0.outcome) }, uniquingKeysWith: { first, _ in first })
        return drills.map { byID[$0.id] }
    }

    private var doneLine: String {
        let right = todayOutcomes.compactMap { $0 }.filter(\.isCorrectCall).count
        return "\(right) of 5 right calls, \(model.todayPoints.signedPoints) points. A new set lands at midnight."
    }

    private var recentDelta: (points: Int, label: String)? {
        if !model.todayAnswers.isEmpty { return (model.todayPoints, "today") }
        let yesterday = model.answers(forDay: model.todayIndex - 1)
        guard !yesterday.isEmpty else { return nil }
        return (yesterday.reduce(0) { $0 + $1.points }, "yesterday")
    }

    // MARK: Actions

    private func startDaily() {
        let drills = model.dailyDrills()
        let outcomes = todayOutcomes
        let start = outcomes.firstIndex(where: { $0 == nil }) ?? 0
        session = SessionRequest(drills: drills, mode: .daily, dayIndex: model.todayIndex, startIndex: start, initialOutcomes: outcomes)
    }

    private func openLaunchOverlay() async {
        guard let overlay = model.takeLaunchOverlay() else { return }
        try? await Task.sleep(nanoseconds: 350_000_000)
        switch overlay {
        case .paywall:
            showPaywall = true
        case .drill:
            startDaily()
            #if DEBUG
            session?.debugSelectLine = 1
            #endif
        case .reveal:
            startDaily()
            #if DEBUG
            session?.debugAutoReveal = true
            #endif
        case .result:
            resultDay = ResultRequest(dayIndex: model.todayIndex)
        default:
            break
        }
    }
}

struct ResultRequest: Identifiable {
    let dayIndex: Int
    var id: Int { dayIndex }
}

/// "Next VETO in 7h 12m", ticking once a minute.
struct NextCountdown: View {
    var light = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            Text("Next VETO in \(remaining(from: context.date))")
                .font(Theme.mono(13))
                .foregroundStyle(light ? Theme.paperMuted : Theme.inkFaint)
        }
    }

    private func remaining(from now: Date) -> String {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let next = calendar.date(byAdding: .day, value: 1, to: start) ?? now
        let minutes = max(0, Int(next.timeIntervalSince(now) / 60))
        let hours = minutes / 60
        return hours > 0 ? "\(hours)h \(minutes % 60)m" : "\(minutes)m"
    }
}
