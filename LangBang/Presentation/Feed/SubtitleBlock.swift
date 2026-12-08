import SwiftUI

/// The sentence, low and large, word by word. The spoken word lights up as it is said,
/// the clip's new word carries the red underline, and a returning word carries a ring.
/// With English on, each word carries a short English label under it and the whole line sits
/// below, so a beginner reads the meaning without tapping. A long press peeks at both when hidden.
struct SubtitleBlock: View {
    let model: FeedViewModel
    let item: FeedViewModel.Item
    let time: Double
    @State private var peeking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch model.subtitleMode {
            case .off:
                Label("Ears only. Brave.", systemImage: "ear")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .glassEffect(cornerRadius: 20, tint: .black.opacity(0.3))
                    .frame(maxWidth: .infinity, alignment: .leading)
            case .japanese, .both:
                FlowLayout(spacing: 1, lineSpacing: 8) {
                    ForEach(Array(item.clip.tokens.enumerated()), id: \.offset) { index, token in
                        let mark = model.mark(for: token, in: item.clip)
                        TokenView(token: token, mark: mark, state: state(of: token),
                                  showReading: model.showsReading(token, mark: mark),
                                  gloss: english ? model.gloss(for: token) : nil) {
                            model.open(tokenIndex: index, in: item)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if english {
                    Text(item.clip.english)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                        .lineSpacing(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .transition(.opacity)
                        .accessibilityIdentifier("english-line")
                }
            }
        }
        .shadow(color: .black.opacity(0.55), radius: 10)
        .onLongPressGesture(minimumDuration: 0.3, perform: {}, onPressingChanged: { pressing in
            withAnimation(LBMotion.press) { peeking = pressing }
        })
    }

    private var english: Bool { model.subtitleMode == .both || peeking }

    private func state(of token: Token) -> TokenView.Timing {
        if time >= token.start && time < token.end { return .speaking }
        return time >= token.end ? .spoken : .upcoming
    }
}

private struct TokenView: View {
    enum Timing { case upcoming, speaking, spoken }

    let token: Token
    let mark: TokenMark
    let state: Timing
    var showReading = true
    var gloss: String?
    let onTap: () -> Void

    var body: some View {
        let text = VStack(alignment: .center, spacing: 2) {
            japanese
            if let gloss {
                Text(gloss)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LBColor.text.opacity(state == .upcoming ? 0.6 : 0.85))
                    .lineLimit(1)
                    .fixedSize()
                    .transition(.opacity)
            }
        }

        if let word = token.word {
            Button(action: onTap) { text }
                .buttonStyle(.plain)
                .accessibilityLabel(token.plain)
                .accessibilityHint(mark == .newWord ? "New word" : mark == .returning ? "Seen before" : "")
                .accessibilityIdentifier("token-\(word)")
        } else {
            text.accessibilityHidden(true)
        }
    }

    private var japanese: some View {
        FuriganaText(token.text, size: 30, color: color, rubyColor: color.opacity(showReading ? 0.85 : 0))
            .padding(.horizontal, 2)
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) {
                if mark == .newWord {
                    Capsule().fill(LBColor.accent).frame(height: 4).padding(.horizontal, 2)
                }
            }
            .overlay {
                if mark == .returning {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(LBColor.text.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [5, 3]))
                        .padding(-3)
                }
            }
            .scaleEffect(state == .speaking ? 1.06 : 1, anchor: .bottom)
            .animation(LBMotion.press, value: state)
    }

    private var color: Color {
        switch state {
        case .speaking: LBColor.text
        case .spoken: LBColor.text
        case .upcoming: mark == .plain ? LBColor.textUpcoming : LBColor.text
        }
    }
}
