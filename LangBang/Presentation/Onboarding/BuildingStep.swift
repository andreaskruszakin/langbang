import SwiftUI

/// Building: four lines roll past under the ¡! mark, each holding for 900 ms before it rolls up into
/// the next, while a red bar fills in step. Then it moves on by itself, about 3.6 seconds in.
/// TunnelVision's personalization setup. Under Reduce Motion the lines cross-fade in place. The back
/// button still works here; leaving cancels the wait.
struct BuildingStep: View {
    let onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The line in the middle, or -1 before the first.
    @State private var current = -1

    private let lines = OnboardingCopy.Building.lines
    private let rowHeight: CGFloat = 40

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            BangMark(size: 64)
                .padding(.bottom, 56)
            ZStack {
                ForEach(lines.indices, id: \.self) { index in
                    line(index)
                }
            }
            .frame(height: rowHeight * 3)
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(current >= 0 ? lines[current] : lines[0])
            bar
                .padding(.top, 20)
            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("building")
        .task { await play() }
    }

    /// The middle line is the one being done; the ones either side sit small and faint.
    private func line(_ index: Int) -> some View {
        let distance = index - current
        let near = abs(distance) <= 1
        return Text(lines[index])
            .font(.system(size: 24, weight: .bold))
            .tracking(-0.24)
            .foregroundStyle(LBColor.paperInk)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, LBOnboard.gutter)
            .scaleEffect(distance == 0 ? 1 : 0.71)
            .offset(y: reduceMotion ? 0 : CGFloat(distance) * rowHeight)
            .opacity(reduceMotion ? (distance == 0 ? 1 : 0) : (distance == 0 ? 1 : (near ? 0.35 : 0)))
    }

    /// Fills a quarter per line, linearly, so its length reads as time.
    private var bar: some View {
        Capsule()
            .fill(LBColor.paperFill)
            .frame(width: LBOnboard.buildingBar.width, height: LBOnboard.buildingBar.height)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(LBColor.accent)
                    .scaleEffect(x: CGFloat(current + 1) / CGFloat(lines.count), y: 1, anchor: .leading)
                    .animation(LBMotion.countdown(0.9), value: current)
            }
            .clipShape(Capsule())
            .accessibilityHidden(true)
    }

    private func play() async {
        for index in lines.indices {
            withAnimation(reduceMotion ? .easeOut(duration: 0.25) : LBMotion.arrive) { current = index }
            try? await Task.sleep(for: LBMotion.buildingLine)
            if Task.isCancelled { return }
        }
        onDone()
    }
}
