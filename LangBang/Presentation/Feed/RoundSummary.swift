import SwiftUI

/// The hand opens over the paused deck. A lookup stacks on this sheet so dismissing
/// the dictionary never starts playback behind the round.
struct RoundSummary: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var lookup: DictionarySelection?
    let model: FeedViewModel

    var body: some View {
        let questions = model.questionsAhead
        ScrollView {
            summary(questions: questions)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(462), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(LBColor.cardDark)
        .presentationCornerRadius(LBFeed.corner)
        .sheet(item: $lookup) { DictionarySheet(selection: $0) }
    }

    private func summary(questions: Int) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("This round")
                    .font(.system(size: 20, weight: .semibold))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 44, height: 44)
                        .studyControl(Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Close")
                .accessibilityIdentifier("round-done")
            }
            if let word = model.handWord, let card = app.card(for: word) {
                HStack(spacing: 16) {
                    Image(card.art).resizable().renderingMode(.template)
                        .scaledToFit().frame(width: 60, height: 60)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.reading).font(.subheadline).foregroundStyle(LBColor.textMuted)
                        Text(card.written).font(LBFont.japanese(32, weight: .bold))
                            .lineLimit(1).minimumScaleFactor(0.5)
                        Text(card.meaning).font(.body)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LBColor.sheetRow, in: RoundedRectangle(cornerRadius: 20))
                VStack(alignment: .leading, spacing: 6) {
                    row("Clips with this word", "\(model.exampleCount)")
                        .accessibilityIdentifier("round-examples")
                    Text("Each clip counts once, after you watch 80%.")
                        .font(.system(size: 13))
                        .foregroundStyle(LBColor.textMuted)
                }
            }
            row("Clips left after this one", "\(model.clipsLeft)")
            row("Quiz", questions == 1 ? "1 question" : "\(questions) questions")
            if let selection = model.handSelection {
                Button("Open dictionary") {
                    Haptics.tap()
                    lookup = selection
                }
                .buttonStyle(PrimaryPillStyle())
                .accessibilityIdentifier("round-dictionary")
            }
        }
        .foregroundStyle(LBColor.text)
        .padding(.horizontal, LBFeed.controlInset)
        .padding(.vertical, 20)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(LBColor.textMuted)
            Spacer()
            Text(value).fontWeight(.medium).monospacedDigit()
        }
        .font(.system(size: 16))
    }
}
