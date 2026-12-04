import SwiftUI

struct OnboardingFlow: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var pro: ProEntitlement

    enum Step {
        case welcome, how, tracks, paywall
    }

    @State private var step: Step = .welcome
    @State private var tracks: Set<Track> = []

    var body: some View {
        ZStack {
            Theme.surface0.ignoresSafeArea()
            switch step {
            case .welcome:
                WelcomeScreen(onStart: { go(.how) }, onRestore: restore)
                    .transition(.opacity)
            case .how:
                HowItWorksScreen(onBack: { go(.welcome) }, onNext: { go(.tracks) })
                    .transition(.opacity)
            case .tracks:
                TrackPickerScreen(selection: $tracks, onBack: { go(.how) }, onNext: { go(.paywall) })
                    .transition(.opacity)
            case .paywall:
                PaywallView(onDone: finish)
                    .transition(.opacity)
            }
        }
        .onAppear {
            #if DEBUG
            if model.launchScreen == .paywall { step = .paywall }
            #endif
        }
    }

    private func go(_ next: Step) {
        withAnimation(.easeOut(duration: 0.2)) { step = next }
    }

    private func finish() {
        model.finishOnboarding(tracks: tracks.isEmpty ? [.everyday] : Track.allCases.filter { tracks.contains($0) })
    }

    private func restore() {
        Task {
            await pro.restore()
            if pro.isPro { finish() }
        }
    }
}

// MARK: Step progress

private struct StepDots: View {
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                Capsule()
                    .fill(i <= current ? Theme.veto : Theme.surface200)
                    .frame(width: 24, height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current + 1) of 3")
    }
}

private struct BackBar: View {
    let step: Int
    let onBack: () -> Void

    var body: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 44, height: 44, alignment: .leading)
            }
            .foregroundStyle(Theme.ink)
            .accessibilityLabel("Back")
            Spacer()
            StepDots(current: step)
        }
    }
}

// MARK: Welcome

struct WelcomeScreen: View {
    let onStart: () -> Void
    let onRestore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Wordmark(size: 26)
            Spacer()
            StampView(size: 54)
                .padding(.leading, 6)
                .padding(.bottom, 26)
            Text("Hard to fool.")
                .font(Theme.display(40, .bold, relativeTo: .largeTitle))
                .foregroundStyle(Theme.ink)
            Text("Machines write more of your work every month. Someone has to catch what they get wrong. Five minutes a day makes that someone you.")
                .font(Theme.text(17))
                .foregroundStyle(Theme.inkMuted)
                .padding(.top, 16)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Tag(text: "5 cards · planted flaws · 4 min")
                .padding(.bottom, 16)
            Button("Get started", action: onStart)
                .buttonStyle(VetoButtonStyle(kind: .veto))
            Button("Restore purchase", action: onRestore)
                .buttonStyle(VetoButtonStyle(kind: .quiet))
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }
}

/// "VETO." set in type: four letters and the orange dot.
struct Wordmark: View {
    var size: CGFloat = 26

    var body: some View {
        (Text("VETO").foregroundColor(Theme.ink) + Text(".").foregroundColor(Theme.veto))
            .font(Theme.display(size, .black, relativeTo: .title))
            .accessibilityLabel("VETO")
    }
}

// MARK: How it works

struct HowItWorksScreen: View {
    let onBack: () -> Void
    let onNext: () -> Void

    private let sample = [
        "Revenue rose 12% to €4.1M",
        "Table: Q3 revenue €3.6M",
        "Margin held at 31%",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackBar(step: 0, onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Tag(text: "How it works", color: Theme.veto)
                        .padding(.top, 8)
                    Text("Most cards hide one mistake.")
                        .font(Theme.display(28, .semibold, relativeTo: .title))
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 8)
                    VStack(alignment: .leading, spacing: 6) {
                        Tag(text: "Q3 summary · Finance", color: Theme.trust)
                            .padding(.bottom, 4)
                        DrillLineRow(text: sample[0], state: .missedFlaw, note: "This one · number drift")
                        DrillLineRow(text: sample[1], state: .normal)
                        DrillLineRow(text: sample[2], state: .normal)
                    }
                    .vetoCard(lifted: true)
                    .padding(.top, 20)
                    VStack(alignment: .leading, spacing: 14) {
                        StepRow(number: 1, title: "Read the work", detail: "Email, sheet, code diff or agent log.")
                        StepRow(number: 2, title: "Swipe VETO or TRUST", detail: "Left stops it. Right lets it ship. Some cards are clean.")
                        StepRow(number: 3, title: "Point and bet", detail: "Tap the line. Say how sure you are.")
                    }
                    .padding(.top, 24)
                }
            }
            .scrollIndicators(.hidden)
            Button("Continue", action: onNext)
                .buttonStyle(VetoButtonStyle(kind: .veto))
                .padding(.top, 12)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

private struct StepRow: View {
    let number: Int
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(Theme.mono(13, bold: true))
                .foregroundStyle(Theme.onVeto)
                .frame(width: 28, height: 28)
                .background(Theme.veto, in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.text(16, weight: .semibold)).foregroundStyle(Theme.ink)
                Text(detail).font(Theme.text(15)).foregroundStyle(Theme.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: Track picker

struct TrackPickerScreen: View {
    @Binding var selection: Set<Track>
    let onBack: () -> Void
    let onNext: () -> Void

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackBar(step: 1, onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Tag(text: "Your track", color: Theme.veto)
                        .padding(.top, 8)
                    Text("What do you review?")
                        .font(Theme.display(26, .semibold, relativeTo: .title))
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 8)
                    Text("Practice uses the kind of work you actually sign off on.")
                        .font(Theme.text(16))
                        .foregroundStyle(Theme.inkMuted)
                        .padding(.top, 8)
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(Track.allCases) { track in
                            TrackTile(track: track, selected: selection.contains(track)) {
                                Haptics.tap()
                                if selection.contains(track) { selection.remove(track) } else { selection.insert(track) }
                            }
                        }
                    }
                    .padding(.top, 22)
                    Text("Pick at least one. Change it any time.")
                        .font(Theme.text(13))
                        .foregroundStyle(Theme.inkFaint)
                        .padding(.top, 14)
                }
            }
            .scrollIndicators(.hidden)
            Button("Continue", action: onNext)
                .buttonStyle(VetoButtonStyle(kind: .veto))
                .disabled(selection.isEmpty)
                .padding(.top, 12)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

struct TrackTile: View {
    let track: Track
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: track.symbol)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(selected ? Theme.veto : Theme.trust)
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.veto)
                    }
                }
                .frame(height: 24)
                Text(track.title)
                    .font(Theme.text(16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(track.subtitle)
                    .font(Theme.text(13))
                    .foregroundStyle(Theme.inkMuted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface100, in: RoundedRectangle(cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(selected ? Theme.veto : Theme.controlBorder, lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(track.title), \(track.subtitle)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
