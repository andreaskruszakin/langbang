import SwiftUI

/// How it works: one round in three rows, the card, the clip and the check, each beside a small
/// moving picture made from the app's own parts. The rows arrive 300 ms apart and each picture
/// plays once as its row lands; then all three replay together every six seconds. Under Reduce
/// Motion the pictures stand in their end state.
struct HowItWorksStep: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rowsIn = 0
    /// Each picture's end state; set back to false and animated forward to replay.
    @State private var played = [false, false, false]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LBOnboard.headingToBody) {
                OnboardingHeading(title: OnboardingCopy.HowItWorks.title)
                    .onboardingRise(0)
                VStack(spacing: 10) {
                    ForEach(Array(OnboardingCopy.HowItWorks.rows.enumerated()), id: \.offset) { index, row in
                        HowRow(number: index + 1, title: row.0, detail: row.1) { picture(index) }
                            .opacity(rowsIn > index ? 1 : 0)
                            .offset(y: rowsIn > index || reduceMotion ? 0 : 14)
                    }
                    Text(OnboardingCopy.HowItWorks.fine)
                        .font(.system(size: 14))
                        .foregroundStyle(LBColor.paperMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 2)
                        .opacity(rowsIn > 2 ? 1 : 0)
                }
                .padding(.horizontal, LBOnboard.gutter)
            }
            .padding(.top, LBOnboard.headingTop)
            .padding(.bottom, LBOnboard.gutter)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .task { await play() }
    }

    @ViewBuilder private func picture(_ index: Int) -> some View {
        switch index {
        case 0: CardPicture(done: played[0])
        case 1: ClipPicture(done: played[1])
        default: CheckPicture(done: played[2])
        }
    }

    private func play() async {
        guard !reduceMotion else {
            withAnimation(.easeOut(duration: 0.3)) { rowsIn = 3; played = [true, true, true] }
            return
        }
        for index in 0..<3 {
            withAnimation(LBMotion.arrive) { rowsIn = index + 1 }
            try? await Task.sleep(for: .milliseconds(120))
            played[index] = true
            try? await Task.sleep(for: .milliseconds(180))
        }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { played = [false, false, false] }
            try? await Task.sleep(for: .milliseconds(60))
            played = [true, true, true]
        }
    }
}

/// One row: the picture on a 96 point tile, the step number and title, and two lines under it.
private struct HowRow<Picture: View>: View {
    let number: Int
    let title: String
    let detail: String
    @ViewBuilder let picture: Picture

    var body: some View {
        HStack(spacing: 14) {
            picture
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text("\(number)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(LBColor.paperMuted)
                        .frame(width: 20, alignment: .leading)
                    Text(title)
                        .font(.system(size: 18, weight: .bold))
                        .tracking(-0.18)
                        .foregroundStyle(LBColor.paperInk)
                }
                Text(detail)
                    .font(.system(size: 14.5))
                    .foregroundStyle(LBColor.paperMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// A small word card with its red frame drops in, tilted, and its first pip fills.
private struct CardPicture: View {
    let done: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(LBColor.paperInk.opacity(0.12))
                .frame(height: 26)
            Text(OnboardingCopy.HowItWorks.sample.word)
                .font(LBFont.japanese(15, weight: .bold))
                .foregroundStyle(LBColor.paperInk)
            Pips(level: done ? 1 : 0, width: 8, height: 3)
                .animation(LBMotion.arrive.delay(0.35), value: done)
        }
        .padding(5)
        .frame(width: 54, height: 74, alignment: .topLeading)
        .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(LBColor.accent, lineWidth: 3))
        .rotationEffect(.degrees(done ? -6 : -16))
        .offset(y: done ? 0 : -18)
        .opacity(done ? 1 : 0)
        .animation(LBMotion.arrive, value: done)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LBColor.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// A subtitle word on black, the way the feed draws one: reading, word, red bar, meaning. The word
/// lights as if spoken.
private struct ClipPicture: View {
    let done: Bool

    var body: some View {
        let sample = OnboardingCopy.HowItWorks.sample
        VStack(spacing: 2) {
            Text(sample.reading)
                .font(.system(size: 10, weight: .medium))
                .opacity(0.82)
            Text(sample.inClip)
                .font(LBFont.japanese(21, weight: .bold))
                .opacity(done ? 1 : 0.4)
                .animation(.easeOut(duration: 0.25).delay(0.15), value: done)
            Capsule()
                .fill(LBColor.accent)
                .frame(height: 3)
                .scaleEffect(x: done ? 1 : 0, anchor: .leading)
                .animation(LBMotion.arrive.delay(0.3), value: done)
                .padding(.vertical, 1)
            Text(sample.meaning)
                .font(.system(size: 10, weight: .medium))
                .opacity(0.82)
        }
        .fixedSize()
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LBColor.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Four answer boxes; one tints green, then the second pip fills in red.
private struct CheckPicture: View {
    let done: Bool

    var body: some View {
        VStack(spacing: 8) {
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow { box(false); box(true) }
                GridRow { box(false); box(false) }
            }
            Pips(level: done ? 2 : 1, hot: done)
                .animation(LBMotion.arrive.delay(0.45), value: done)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LBColor.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func box(_ right: Bool) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(right && done ? LBColor.right.opacity(0.3) : LBColor.paperCard)
            .frame(width: 34, height: 20)
            .animation(.easeOut(duration: 0.2).delay(0.15), value: done)
    }
}
