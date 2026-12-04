import SwiftUI

struct PracticeView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var pro: ProEntitlement
    @State private var session: SessionRequest?
    @State private var showPaywall = false

    private let roundSize = 8

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Practice")
                    .font(Theme.display(28, .bold, relativeTo: .largeTitle))
                    .foregroundStyle(Theme.ink)
                    .frame(minHeight: 44)
                if pro.isPro {
                    focusCard
                    tracksSection
                    flawTypesSection
                } else {
                    lockedIntro
                }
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
        .sheet(isPresented: $showPaywall) {
            PaywallView(onDone: { showPaywall = false })
                .environmentObject(model)
                .environmentObject(pro)
        }
    }

    // MARK: Pro

    private var weakest: FlawType? { model.weakestFlawTypes.first }

    private var focusCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Tag(text: "Aimed at you", color: Theme.veto)
            Text(weakest.map { "Drill \($0.title.lowercased())." } ?? "Mixed round.")
                .font(Theme.display(26, .semibold, relativeTo: .title))
                .foregroundStyle(Theme.ink)
                .padding(.top, 10)
            Text(focusLine)
                .font(Theme.text(16))
                .foregroundStyle(Theme.inkMuted)
                .padding(.top, 8)
                .fixedSize(horizontal: false, vertical: true)
            Button("Start \(roundSize) cards") { start(focus: weakest) }
                .buttonStyle(VetoButtonStyle(kind: .veto))
                .padding(.top, 20)
        }
        .vetoCard(lifted: true)
    }

    private var focusLine: String {
        guard let weakest else { return "Eight cards from your tracks." }
        if let spot = model.blindSpots.first(where: { $0.flawType == weakest }) {
            return "You catch \(spot.percent)% of these. \(weakest.definition)"
        }
        return "You haven't met this one yet. \(weakest.definition)"
    }

    private var tracksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            header("By track")
            ForEach(Track.allCases) { track in
                Button { start(track: track) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: track.symbol)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.trust)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(Theme.text(16, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            Text(track.subtitle)
                                .font(Theme.text(13))
                                .foregroundStyle(Theme.inkMuted)
                        }
                        Spacer()
                        if model.data.tracks.contains(track) {
                            Tag(text: "Yours", color: Theme.veto)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                    }
                    .vetoPanel()
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var flawTypesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            header("By flaw type")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(FlawType.allCases) { type in
                    Button { start(focus: type) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(type.title)
                                .font(Theme.text(15, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            Text(rate(for: type))
                                .font(Theme.mono(12))
                                .foregroundStyle(Theme.inkFaint)
                        }
                        .vetoPanel()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func rate(for type: FlawType) -> String {
        guard let spot = model.blindSpots.first(where: { $0.flawType == type }) else { return "Not met yet" }
        return "\(spot.percent)% caught"
    }

    // MARK: Free

    private var lockedIntro: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Tag(text: "VETO Pro", color: Theme.veto)
                Spacer()
                LockBadge()
            }
            Text("Five a day keeps you sharp. Practice makes you hard to fool.")
                .font(Theme.display(24, .semibold, relativeTo: .title))
                .foregroundStyle(Theme.ink)
                .padding(.top, 12)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 10) {
                bullet("Rounds of eight from the work you actually review")
                bullet("Aimed at the flaw types you miss most")
                bullet("Full blind spots, calibration and history")
            }
            .padding(.top, 16)
            Button("See Pro") { showPaywall = true }
                .buttonStyle(VetoButtonStyle(kind: .veto))
                .padding(.top, 22)
        }
        .vetoCard(lifted: true)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.veto)
                .padding(.top, 2)
            Text(text)
                .font(Theme.text(15))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(Theme.display(18, .semibold, relativeTo: .headline))
            .foregroundStyle(Theme.ink)
            .padding(.top, 8)
    }

    // MARK: Actions

    private func start(focus: FlawType? = nil, track: Track? = nil) {
        let drills = model.practiceDrills(focus: focus, track: track, count: roundSize)
        guard !drills.isEmpty else { return }
        session = SessionRequest(drills: drills, mode: .practice, dayIndex: nil)
    }
}
