import SwiftUI

/// What a session plays: today's five, or a practice round.
struct SessionRequest: Identifiable {
    let id = UUID()
    let drills: [Drill]
    let mode: Mode
    let dayIndex: Int?
    var startIndex: Int = 0
    var initialOutcomes: [Outcome?] = []
    #if DEBUG
    var debugSelectLine: Int?
    var debugAutoReveal = false
    #endif
}

struct DrillSessionView: View {
    let request: SessionRequest
    let onClose: () -> Void

    @EnvironmentObject private var model: AppModel

    @State private var index: Int
    @State private var outcomes: [Outcome?]
    @State private var selectedLine: Int?
    @State private var confidence: Double = 70
    @State private var revealed: Answer?
    @State private var sessionAnswers: [Answer] = []
    @State private var drag: CGSize = .zero
    @State private var stamp: Decision?
    @State private var hint: String?
    @State private var committing = false
    @State private var finished = false

    private let swipeThreshold: CGFloat = 110

    init(request: SessionRequest, onClose: @escaping () -> Void) {
        self.request = request
        self.onClose = onClose
        _index = State(initialValue: min(request.startIndex, max(request.drills.count - 1, 0)))
        let base = request.initialOutcomes.count == request.drills.count
            ? request.initialOutcomes
            : Array(repeating: nil, count: request.drills.count)
        _outcomes = State(initialValue: base)
    }

    var body: some View {
        ZStack {
            Theme.surface0.ignoresSafeArea()
            if finished {
                finishedView
                    .transition(.opacity)
            } else if request.drills.isEmpty {
                emptyView
            } else {
                playView
            }
        }
        .onAppear(perform: applyDebug)
    }

    private var current: Drill { request.drills[index] }
    private var isLast: Bool { index + 1 >= request.drills.count }

    // MARK: Play

    private var playView: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, 20)
                .padding(.top, 8)
            if let revealed {
                ScrollView {
                    VStack(spacing: 16) {
                        card(interactive: false)
                        RevealPanel(drill: current, answer: revealed)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 16)
                }
                .scrollIndicators(.hidden)
                Button(isLast ? (request.mode == .daily ? "See result" : "Finish") : "Next card", action: next)
                    .buttonStyle(VetoButtonStyle(kind: .secondary))
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            } else {
                Spacer(minLength: 16)
                card(interactive: true)
                    .background(alignment: .bottom) { deckBehind }
                    .padding(.horizontal, 20)
                Spacer(minLength: 28)
                controls
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 12) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(width: 44, height: 44, alignment: .leading)
                }
                .foregroundStyle(Theme.inkMuted)
                .accessibilityLabel("Close")
                Spacer()
                Tag(text: request.mode == .daily ? "Daily VETO #\(request.dayIndex ?? 0)" : "Practice", color: Theme.veto)
                Spacer()
                Text("\(index + 1)/\(request.drills.count)")
                    .font(Theme.mono(14, bold: true))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, alignment: .trailing)
                    .accessibilityLabel("Card \(index + 1) of \(request.drills.count)")
            }
            ProgressSegments(outcomes: outcomes, current: index)
        }
    }

    private func card(interactive: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: current.track.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.trust)
                Tag(text: current.source, color: Theme.trust)
                    .lineLimit(1)
            }
            .padding(.bottom, 6)
            ForEach(Array(current.lines.enumerated()), id: \.offset) { i, line in
                if interactive {
                    Button {
                        Haptics.tap()
                        hint = nil
                        selectedLine = selectedLine == i ? nil : i
                    } label: {
                        DrillLineRow(text: line, state: selectedLine == i ? .selected : .normal)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Line \(i + 1): \(line)")
                    .accessibilityAddTraits(selectedLine == i ? .isSelected : [])
                    .accessibilityHint("Marks this line as the flaw")
                } else {
                    DrillLineRow(text: line, state: lineState(i), note: lineNote(i))
                }
            }
        }
        .vetoCard(padding: 16, lifted: interactive)
        .overlay(alignment: .topTrailing) { swipeLabel }
        .overlay { stampOverlay }
        .offset(x: interactive ? drag.width : 0, y: interactive ? drag.height * 0.12 : 0)
        .rotationEffect(.degrees(interactive ? Double(max(-12, min(12, drag.width / 18))) : 0))
        .gesture(swipe, including: interactive ? .all : .subviews)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Veto") { commit(.veto) }
        .accessibilityAction(named: "Trust") { commit(.trust) }
    }

    /// The cards still to come, peeking out under the current one.
    private var deckBehind: some View {
        let behind = min(2, request.drills.count - index - 1)
        return ZStack {
            ForEach(Array(stride(from: behind, through: 1, by: -1)), id: \.self) { depth in
                RoundedRectangle(cornerRadius: 22)
                    .fill(Theme.surface100)
                    .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.line, lineWidth: 1))
                    .scaleEffect(x: 1 - 0.05 * CGFloat(depth), y: 1, anchor: .bottom)
                    .offset(y: 10 * CGFloat(depth))
                    .opacity(1 - 0.35 * Double(depth))
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var swipeLabel: some View {
        if revealed == nil, stamp == nil, abs(drag.width) > 24 {
            let isVeto = drag.width < 0
            Text(isVeto ? "VETO" : "TRUST")
                .font(Theme.display(16, .extraBold, relativeTo: .headline))
                .foregroundStyle(isVeto ? Theme.veto : Theme.trust)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isVeto ? Theme.veto : Theme.trust, lineWidth: 2))
                .opacity(min(1, Double(abs(drag.width) / swipeThreshold)))
                .padding(14)
        }
    }

    @ViewBuilder
    private var stampOverlay: some View {
        switch stamp {
        case .some(.veto):
            StampView(size: 46).transition(.scale(scale: 1.6).combined(with: .opacity))
        case .some(.trust):
            TrustStamp().transition(.scale(scale: 1.6).combined(with: .opacity))
        case .none:
            EmptyView()
        }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard revealed == nil, !committing else { return }
                drag = value.translation
            }
            .onEnded { value in
                guard revealed == nil, !committing else { return }
                let projected = value.translation.width + (value.predictedEndTranslation.width - value.translation.width) * 0.25
                if projected <= -swipeThreshold {
                    commit(.veto)
                } else if projected >= swipeThreshold {
                    commit(.trust)
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { drag = .zero }
                }
            }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            ConfidencePicker(value: $confidence)
            Text(hint ?? "Tap the line you'd stop. Swipe left to veto, right to trust.")
                .font(Theme.text(14, weight: hint == nil ? .regular : .semibold))
                .foregroundStyle(hint == nil ? Theme.inkFaint : Theme.veto)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.updatesFrequently)
            HStack(spacing: 12) {
                Button("Veto") { commit(.veto) }
                    .buttonStyle(VetoButtonStyle(kind: .veto))
                    .accessibilityHint("Stops this work. Needs a marked line.")
                Button("Trust") { commit(.trust) }
                    .buttonStyle(VetoButtonStyle(kind: .trust))
                    .accessibilityHint("Lets this work ship.")
            }
            .disabled(committing)
        }
    }

    // MARK: Reveal states

    private func lineState(_ i: Int) -> LineState {
        guard let answer = revealed else { return selectedLine == i ? .selected : .normal }
        if let flaw = current.flawLine, i == flaw {
            return answer.outcome == .caught ? .flaw : .missedFlaw
        }
        if answer.selectedLine == i { return .wrongPick }
        return .dimmed
    }

    private func lineNote(_ i: Int) -> String? {
        guard let answer = revealed else { return nil }
        if let flaw = current.flawLine, i == flaw, let type = current.flawType {
            return answer.outcome == .caught ? "You caught it · \(type.title)" : "The flaw · \(type.title)"
        }
        if answer.selectedLine == i {
            return current.isFlawed ? "Your pick" : "Your pick · this line was fine"
        }
        return nil
    }

    // MARK: Actions

    private func commit(_ decision: Decision) {
        guard revealed == nil, !committing, !request.drills.isEmpty else { return }
        if decision == .veto, selectedLine == nil {
            hint = "Tap the line you'd stop, then veto."
            Haptics.result(false)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { drag = .zero }
            return
        }
        committing = true
        hint = nil
        let answer = model.answer(
            current, mode: request.mode, dayIndex: request.dayIndex, decision: decision,
            selectedLine: decision == .veto ? selectedLine : nil, confidence: Int(confidence)
        )
        sessionAnswers.append(answer)
        if decision == .veto { Haptics.veto() } else { Haptics.trust() }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.65)) {
            drag = .zero
            stamp = decision
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            withAnimation(.easeOut(duration: 0.25)) {
                revealed = answer
                outcomes[index] = answer.outcome
                stamp = nil
            }
            Haptics.result(answer.outcome.isCorrectCall)
            committing = false
        }
    }

    private func next() {
        guard !isLast else {
            withAnimation(.easeOut(duration: 0.25)) { finished = true }
            return
        }
        withAnimation(.easeOut(duration: 0.2)) {
            index += 1
            selectedLine = nil
            revealed = nil
            hint = nil
            drag = .zero
        }
    }

    private func applyDebug() {
        #if DEBUG
        if let line = request.debugSelectLine, current.lines.indices.contains(line) {
            selectedLine = line
            confidence = 80
        }
        if request.debugAutoReveal {
            confidence = 80
            if let flaw = current.flawLine {
                selectedLine = flaw
                commit(.veto)
            } else {
                commit(.trust)
            }
        }
        #endif
    }

    // MARK: End states

    @ViewBuilder
    private var finishedView: some View {
        if request.mode == .daily, let day = request.dayIndex {
            DayResultView(dayIndex: day, onClose: onClose)
        } else {
            PracticeSummaryView(answers: sessionAnswers, onClose: onClose)
        }
    }

    private var emptyView: some View {
        VStack(spacing: 16) {
            Text("No cards to play right now.")
                .font(Theme.display(22, .semibold, relativeTo: .title2))
                .foregroundStyle(Theme.ink)
            Button("Close", action: onClose)
                .buttonStyle(VetoButtonStyle(kind: .secondary))
        }
        .padding(20)
    }
}

/// The cyan counterpart of the VETO stamp.
struct TrustStamp: View {
    var body: some View {
        Text("TRUST")
            .font(Theme.display(40, .black, relativeTo: .largeTitle))
            .foregroundStyle(Theme.trust)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Theme.surface0.opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.trust, lineWidth: 5))
            .rotationEffect(.degrees(7))
            .accessibilityHidden(true)
    }
}

/// What the card was, and what the call earned.
struct RevealPanel: View {
    let drill: Drill
    let answer: Answer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(answer.outcome.title)
                    .font(Theme.display(22, .bold, relativeTo: .title2))
                    .foregroundStyle(titleColor)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 12)
                Text(answer.points.signedPoints)
                    .font(Theme.mono(18, bold: true))
                    .foregroundStyle(answer.points >= 0 ? Theme.veto : Theme.inkMuted)
                    .accessibilityLabel("\(answer.points) points")
            }
            Text(drill.headline)
                .font(Theme.verdict(24))
                .foregroundStyle(Theme.ink)
                .padding(.top, 12)
                .fixedSize(horizontal: false, vertical: true)
            Text(drill.explanation)
                .font(Theme.text(16))
                .foregroundStyle(Theme.inkMuted)
                .padding(.top, 8)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Theme.line).padding(.vertical, 14)
            if let type = drill.flawType {
                Tag(text: type.title, color: Theme.veto)
                Text(type.definition)
                    .font(Theme.text(14))
                    .foregroundStyle(Theme.inkMuted)
                    .padding(.top, 4)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Tag(text: "Clean card", color: Theme.trust)
                Text("Nothing was planted. Some work is fine as written; knowing when to sign off is half the job.")
                    .font(Theme.text(14))
                    .foregroundStyle(Theme.inkMuted)
                    .padding(.top, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("You bet \(answer.confidence)% sure.")
                .font(Theme.mono(12))
                .foregroundStyle(Theme.inkFaint)
                .padding(.top, 12)
        }
        .vetoPanel()
    }

    private var titleColor: Color {
        switch answer.outcome {
        case .caught: return Theme.veto
        case .cleared: return Theme.trust
        case .wrongLine: return Theme.ink
        case .missed, .falseAlarm: return Theme.inkMuted
        }
    }
}
