import SwiftUI

struct DayResultView: View {
    let dayIndex: Int
    let onClose: () -> Void

    @EnvironmentObject private var model: AppModel
    @State private var shareImage: Image?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(width: 44, height: 44, alignment: .leading)
                }
                .foregroundStyle(Theme.inkMuted)
                .accessibilityLabel("Close")
                Spacer()
                Tag(text: "Daily VETO #\(dayIndex)", color: Theme.veto)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(rightCalls)/\(drills.count)")
                        .font(Theme.display(64, .black, relativeTo: .largeTitle))
                        .foregroundStyle(Theme.ink)
                        .accessibilityLabel("\(rightCalls) right calls out of \(drills.count)")
                    Text(ResultCopy.verdict(right: rightCalls, total: drills.count))
                        .font(Theme.verdict(28))
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 2)
                    ResultSquares(outcomes: outcomes, size: 50)
                        .padding(.top, 20)
                    HStack(spacing: 12) {
                        stat(title: "Points", value: dayPoints.signedPoints, color: dayPoints >= 0 ? Theme.veto : Theme.inkMuted)
                        stat(title: "Score", value: "\(model.data.score)", color: Theme.ink)
                        stat(title: "Streak", value: "\(model.streak)", color: Theme.ink)
                    }
                    .padding(.top, 22)

                    Tag(text: "The cards")
                        .padding(.top, 28)
                        .padding(.bottom, 10)
                    VStack(spacing: 8) {
                        ForEach(Array(drills.enumerated()), id: \.element.id) { _, drill in
                            CardSummaryRow(drill: drill, answer: answerByDrill[drill.id])
                        }
                    }
                    NextCountdown()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 20)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 4) {
                if let shareImage {
                    ShareLink(
                        item: shareImage,
                        message: Text(shareText),
                        preview: SharePreview("Daily VETO #\(dayIndex)", image: shareImage)
                    ) {
                        Label("Share result", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(VetoButtonStyle(kind: .veto))
                }
                Button("Done", action: onClose)
                    .buttonStyle(VetoButtonStyle(kind: .quiet))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
        .background(Theme.surface0.ignoresSafeArea())
        .onAppear { renderShareImage() }
    }

    private func stat(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Tag(text: title)
            Text(value)
                .font(Theme.display(22, .bold, relativeTo: .title2))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .vetoPanel()
    }

    // MARK: Data

    private var drills: [Drill] { model.dailyDrills(dayIndex: dayIndex) }

    private var answerByDrill: [String: Answer] {
        Dictionary(model.answers(forDay: dayIndex).map { ($0.drillID, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private var outcomes: [Outcome?] { drills.map { answerByDrill[$0.id]?.outcome } }
    private var rightCalls: Int { outcomes.compactMap { $0 }.filter(\.isCorrectCall).count }
    private var dayPoints: Int { model.answers(forDay: dayIndex).reduce(0) { $0 + $1.points } }

    private var shareText: String {
        let squares = outcomes.map { outcome -> String in
            guard let outcome else { return "⬜" }
            return outcome.isCorrectCall ? "🟧" : "⬛"
        }.joined()
        return "Daily VETO #\(dayIndex) · \(rightCalls)/\(drills.count)\n\(squares)\nCan you spot the planted flaws?"
    }

    private func renderShareImage() {
        let card = ShareCardView(
            dayIndex: dayIndex,
            outcomes: outcomes,
            right: rightCalls,
            total: drills.count,
            tier: model.tier
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let uiImage = renderer.uiImage {
            shareImage = Image(uiImage: uiImage)
        }
    }
}

enum ResultCopy {
    static func verdict(right: Int, total: Int) -> String {
        let through = total - right
        switch through {
        case ..<1: return "Nothing got past you."
        case 1: return "One got through."
        case 2: return "Two got through."
        default: return "\(through) got through. Tomorrow."
        }
    }
}

private struct CardSummaryRow: View {
    let drill: Drill
    let answer: Answer?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 5)
                .fill(Theme.color(for: answer?.outcome))
                .frame(width: 18, height: 18)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(answer?.outcome.title ?? "Not played")
                    .font(Theme.text(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(drill.headline)
                    .font(Theme.text(14))
                    .foregroundStyle(Theme.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(drill.flawType?.title ?? "Clean card")
                    .font(Theme.mono(11, bold: true))
                    .foregroundStyle(drill.isFlawed ? Theme.veto : Theme.trust)
            }
            Spacer(minLength: 8)
            if let answer {
                Text(answer.points.signedPoints)
                    .font(Theme.mono(14, bold: true))
                    .foregroundStyle(answer.points >= 0 ? Theme.veto : Theme.inkMuted)
            }
        }
        .vetoPanel()
        .accessibilityElement(children: .combine)
    }
}

/// The light share card: squares and a verdict, never the answers.
struct ShareCardView: View {
    let dayIndex: Int
    let outcomes: [Outcome?]
    let right: Int
    let total: Int
    let tier: Tier

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                (Text("VETO").foregroundColor(Theme.paperInk) + Text(".").foregroundColor(Theme.veto))
                    .font(Theme.display(24, .black))
                Spacer()
                Text("DAILY #\(dayIndex)")
                    .font(Theme.mono(13, bold: true))
                    .tracking(2)
                    .foregroundStyle(Theme.paperMuted)
            }
            Spacer()
            Text("\(right)/\(total)")
                .font(Theme.display(84, .black))
                .foregroundStyle(Theme.paperInk)
            Text(ResultCopy.verdict(right: right, total: total))
                .font(Theme.verdict(30))
                .foregroundStyle(Theme.paperInk)
            ResultSquares(outcomes: outcomes, size: 44, light: true)
                .padding(.top, 22)
            Spacer()
            HStack {
                Text("Can you spot the planted flaws?")
                    .font(Theme.text(15, weight: .semibold))
                    .foregroundStyle(Theme.paperMuted)
                Spacer()
                Text(tier.title.uppercased())
                    .font(Theme.mono(12, bold: true))
                    .tracking(2)
                    .foregroundStyle(Theme.paperVetoInk)
            }
        }
        .padding(28)
        .frame(width: 360, height: 450)
        .background(Theme.paper)
        .environment(\.colorScheme, .light)
    }
}
