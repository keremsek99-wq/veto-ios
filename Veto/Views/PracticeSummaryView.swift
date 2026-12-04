import SwiftUI

struct PracticeSummaryView: View {
    let answers: [Answer]
    let onClose: () -> Void

    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Tag(text: "Practice round", color: Theme.veto)
                        .padding(.top, 24)
                    Text("\(right)/\(answers.count)")
                        .font(Theme.display(64, .black, relativeTo: .largeTitle))
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 6)
                        .accessibilityLabel("\(right) right calls out of \(answers.count)")
                    Text(ResultCopy.verdict(right: right, total: answers.count))
                        .font(Theme.verdict(28))
                        .foregroundStyle(Theme.ink)
                    ResultSquares(outcomes: answers.map { Optional($0.outcome) }, size: 30)
                        .padding(.top, 18)
                    HStack(spacing: 12) {
                        panel(title: "Points", value: points.signedPoints, color: points >= 0 ? Theme.veto : Theme.inkMuted)
                        panel(title: "Score", value: "\(model.data.score)", color: Theme.ink)
                    }
                    .padding(.top, 22)
                    if !byType.isEmpty {
                        Tag(text: "By flaw type")
                            .padding(.top, 26)
                            .padding(.bottom, 10)
                        VStack(spacing: 8) {
                            ForEach(byType, id: \.type) { row in
                                HStack {
                                    Text(row.type.title)
                                        .font(Theme.text(15, weight: .semibold))
                                        .foregroundStyle(Theme.ink)
                                    Spacer()
                                    Text("\(row.caught) of \(row.seen) caught")
                                        .font(Theme.mono(13))
                                        .foregroundStyle(row.caught == row.seen ? Theme.veto : Theme.inkMuted)
                                }
                                .vetoPanel()
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            Button("Done", action: onClose)
                .buttonStyle(VetoButtonStyle(kind: .secondary))
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
        }
        .background(Theme.surface0.ignoresSafeArea())
    }

    private func panel(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Tag(text: title)
            Text(value)
                .font(Theme.display(22, .bold, relativeTo: .title2))
                .foregroundStyle(color)
        }
        .vetoPanel()
    }

    private var right: Int { answers.filter { $0.outcome.isCorrectCall }.count }
    private var points: Int { answers.reduce(0) { $0 + $1.points } }

    private struct TypeRow {
        let type: FlawType
        let seen: Int
        let caught: Int
    }

    private var byType: [TypeRow] {
        let grouped = Dictionary(grouping: answers.filter { $0.flawType != nil }) { $0.flawType! }
        return grouped.map { type, list in
            TypeRow(type: type, seen: list.count, caught: list.filter { $0.outcome == .caught }.count)
        }
        .sorted { $0.type.title < $1.type.title }
    }
}
