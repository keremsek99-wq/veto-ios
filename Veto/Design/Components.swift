import SwiftUI
import UIKit

/// Uppercase mono eyebrow, e.g. "DAILY VETO #212".
struct Tag: View {
    let text: String
    var color: Color = Theme.inkFaint

    var body: some View {
        Text(text.uppercased())
            .font(Theme.mono(12, bold: true))
            .tracking(2)
            .foregroundStyle(color)
    }
}

enum VetoButtonKind {
    /// Orange fill: the VETO verb, or the one main forward action of a screen.
    case veto
    /// Cyan outline: the TRUST verb.
    case trust
    /// Neutral outline: continue when orange is already used on screen.
    case secondary
    /// Plain text.
    case quiet
}

struct VetoButtonStyle: ButtonStyle {
    var kind: VetoButtonKind = .veto
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .frame(maxWidth: kind == .quiet ? nil : .infinity, minHeight: kind == .quiet ? 44 : 56)
            .contentShape(Rectangle())
        return Group {
            switch kind {
            case .veto:
                label
                    .font(Theme.display(18, .extraBold, relativeTo: .headline))
                    .textCase(.uppercase)
                    .foregroundStyle(isEnabled ? Theme.onVeto : Theme.inkFaint)
                    .background(isEnabled ? Theme.veto : Theme.surface200, in: RoundedRectangle(cornerRadius: 14))
            case .trust:
                label
                    .font(Theme.display(18, .extraBold, relativeTo: .headline))
                    .textCase(.uppercase)
                    .foregroundStyle(isEnabled ? Theme.trust : Theme.inkFaint)
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(isEnabled ? Theme.trust : Theme.controlBorder, lineWidth: 2))
            case .secondary:
                label
                    .font(Theme.display(18, .extraBold, relativeTo: .headline))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.ink)
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.controlBorder, lineWidth: 2))
            case .quiet:
                label
                    .font(Theme.text(16, weight: .semibold))
                    .foregroundStyle(Theme.inkMuted)
            }
        }
        .opacity(configuration.isPressed ? 0.75 : 1)
        .scaleEffect(configuration.isPressed ? 0.98 : 1)
        .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension View {
    /// The card surface used by drill cards and panels.
    func vetoCard(padding: CGFloat = 20, lifted: Bool = false) -> some View {
        self
            .padding(padding)
            .background(Theme.surface100, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.line, lineWidth: 1))
            .shadow(color: .black.opacity(lifted ? 0.5 : 0), radius: lifted ? 30 : 0, y: lifted ? 24 : 0)
    }

    func vetoPanel() -> some View {
        self
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface100, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, lineWidth: 1))
    }
}

enum LineState: Equatable {
    case normal, selected, flaw, missedFlaw, wrongPick, dimmed
}

/// One tappable line on a drill card.
struct DrillLineRow: View {
    let text: String
    let state: LineState
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .font(Theme.text(19))
                .foregroundStyle(state == .dimmed ? Theme.inkMuted : Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let note {
                Text(note.uppercased())
                    .font(Theme.mono(12, bold: true))
                    .tracking(1)
                    .foregroundStyle(state == .wrongPick ? Theme.inkMuted : Theme.veto)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: RoundedRectangle(cornerRadius: 8))
        .overlay(border)
        .shadow(color: state == .flaw ? Theme.veto.opacity(0.35) : .clear, radius: 14, y: 8)
    }

    private var background: Color {
        switch state {
        case .selected: return Theme.trustSoft
        case .flaw, .missedFlaw: return Theme.vetoSoft
        default: return .clear
        }
    }

    @ViewBuilder
    private var border: some View {
        switch state {
        case .selected:
            RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.trust, lineWidth: 2)
        case .flaw:
            RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.veto, lineWidth: 2)
        case .missedFlaw:
            RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.veto, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
        case .wrongPick:
            RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.controlBorder, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
        default:
            RoundedRectangle(cornerRadius: 8).strokeBorder(Color.clear, lineWidth: 2)
        }
    }
}

/// The five result squares. Orange = right call, grey = wrong call, outline = not played.
struct ResultSquares: View {
    let outcomes: [Outcome?]
    var size: CGFloat = 44
    var light = false

    var body: some View {
        HStack(spacing: size * 0.18) {
            ForEach(Array(outcomes.enumerated()), id: \.offset) { _, outcome in
                RoundedRectangle(cornerRadius: size * 0.18)
                    .fill(fill(outcome))
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.18)
                            .strokeBorder(outcome == nil ? Theme.controlBorder : .clear, lineWidth: 2)
                    )
                    .frame(width: size, height: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func fill(_ outcome: Outcome?) -> Color {
        guard let outcome else { return .clear }
        if outcome.isCorrectCall { return Theme.veto }
        return light ? Theme.paperMiss : Theme.miss
    }

    private var accessibilityText: String {
        let right = outcomes.compactMap { $0 }.filter(\.isCorrectCall).count
        let played = outcomes.compactMap { $0 }.count
        return "\(right) right out of \(played) played, \(outcomes.count) cards"
    }
}

/// Progress across a session: played cards coloured by result, current card outlined in cyan.
struct ProgressSegments: View {
    let outcomes: [Outcome?]
    let current: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(outcomes.enumerated()), id: \.offset) { index, outcome in
                Capsule()
                    .fill(outcome.map { $0.isCorrectCall ? Theme.veto : Theme.miss } ?? Theme.surface200)
                    .overlay(Capsule().strokeBorder(index == current && outcome == nil ? Theme.trust : .clear, lineWidth: 1))
                    .frame(height: 6)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The rotated VETO stamp that lands on a card.
struct StampView: View {
    var size: CGFloat = 44

    var body: some View {
        Text("VETO")
            .font(Theme.display(size, .black, relativeTo: .largeTitle))
            .foregroundStyle(Theme.veto)
            .padding(.horizontal, size * 0.4)
            .padding(.vertical, size * 0.15)
            .background(Theme.surface0.opacity(0.55), in: RoundedRectangle(cornerRadius: size * 0.3))
            .overlay(RoundedRectangle(cornerRadius: size * 0.3).strokeBorder(Theme.veto, lineWidth: max(4, size * 0.13)))
            .rotationEffect(.degrees(-9))
            .accessibilityHidden(true)
    }
}

/// The 50–100% bet placed before every reveal.
struct ConfidencePicker: View {
    @Binding var value: Double

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Tag(text: "How sure?")
                Spacer()
                Text("\(Int(value))% sure")
                    .font(Theme.mono(14))
                    .foregroundStyle(Theme.ink)
            }
            Slider(value: $value, in: 50...100, step: 10)
                .tint(Theme.trust)
                .accessibilityLabel("How sure are you")
                .accessibilityValue("\(Int(value)) percent")
        }
    }
}

struct LockBadge: View {
    var body: some View {
        Label("Pro", systemImage: "lock.fill")
            .font(Theme.mono(12, bold: true))
            .foregroundStyle(Theme.veto)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .overlay(Capsule().strokeBorder(Theme.veto, lineWidth: 1))
    }
}

struct TierPill: View {
    let tier: Tier

    var body: some View {
        Text(tier.title.uppercased())
            .font(Theme.mono(12, bold: true))
            .tracking(2)
            .foregroundStyle(Theme.veto)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .overlay(Capsule().strokeBorder(Theme.veto, lineWidth: 1))
    }
}

enum Haptics {
    static func veto() { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() }
    static func trust() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    static func result(_ correct: Bool) {
        UINotificationFeedbackGenerator().notificationOccurred(correct ? .success : .warning)
    }
    static func tap() { UISelectionFeedbackGenerator().selectionChanged() }
}

extension Int {
    /// "+16" / "−12" with a real minus sign.
    var signedPoints: String {
        self >= 0 ? "+\(self)" : "−\(abs(self))"
    }
}
