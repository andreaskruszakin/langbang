import SwiftUI

/// The welcome: one word, "delicious", in every language LangBang plans to teach, set as a tilted
/// cloud of chips like TunnelVision's habit cloud, with the promise under it.
struct WelcomeStep: View {
    @State private var arrived = false

    private var rows: [[Language]] {
        let all = Language.catalogue
        return (0..<6).map { row in (0..<6).map { all[(row * 4 + $0 + 1) % all.count] } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("LANGBANG")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(LBColor.text)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)

            // The cloud is wider than the screen; it sits in an overlay so it never widens the layout.
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                            HStack(spacing: 10) {
                                ForEach(Array(row.enumerated()), id: \.offset) { _, language in
                                    WordChip(language: language, lit: index == 2 && language.id == "ja")
                                }
                            }
                            .offset(x: CGFloat(index % 2 == 0 ? -60 : -150) + (arrived ? 0 : 40))
                        }
                    }
                    .fixedSize()
                    .rotationEffect(.degrees(-12))
                }
                .clipped()
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.55),
                                         .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
            .opacity(arrived ? 1 : 0)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 10) {
                Text("Learn any language by scrolling")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(LBColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Short clips of real sentences. Tap the one word you don't know, and it comes back later in a new clip.")
                    .font(.system(size: 16))
                    .foregroundStyle(LBColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .onAppear {
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.9)) { arrived = true }
        }
    }
}

private struct WordChip: View {
    let language: Language
    /// The one chip in the accent: Japanese, the language that is live.
    var lit = false

    var body: some View {
        HStack(spacing: 6) {
            Text(language.sample)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(lit ? LBColor.onAccent : LBColor.text)
            Text(language.name)
                .font(.system(size: 12))
                .foregroundStyle(lit ? LBColor.onAccent.opacity(0.6) : LBColor.textMuted)
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(lit ? LBColor.accent : LBColor.card, in: Capsule())
        .overlay(Capsule().strokeBorder(LBColor.hairline))
        .fixedSize()
    }
}
