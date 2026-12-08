import SwiftUI

/// Today's clips against the daily goal, as a ring in the feed's top bar. It ticks up with a pop on
/// every clip and turns red with a check once the goal is reached.
struct TodayRing: View {
    @Environment(AppModel.self) private var app
    @State private var pop = false

    var body: some View {
        let done = app.today.clips >= app.goal.clips
        let progress = min(1, Double(app.today.clips) / Double(max(app.goal.clips, 1)))
        HStack(spacing: 6) {
            ZStack {
                Circle().stroke(LBColor.text.opacity(0.22), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(done ? LBColor.accent : LBColor.text, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(LBMotion.arrive, value: progress)
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(LBColor.text)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: 20, height: 20)
            Text("\(app.today.clips)")
                .font(.system(size: 17, weight: .bold))
                .contentTransition(.numericText())
                .monospacedDigit()
        }
        .foregroundStyle(LBColor.text)
        .padding(.horizontal, 12)
        .frame(height: 36)
        .glassEffect(cornerRadius: 18, tint: .black.opacity(0.25))
        .scaleEffect(pop ? 1.12 : 1)
        .onChange(of: app.today.clips) { _, _ in
            withAnimation(LBMotion.pop) { pop = true }
            Task {
                try? await Task.sleep(for: .milliseconds(160))
                withAnimation(LBMotion.arrive) { pop = false }
            }
        }
        .animation(LBMotion.pop, value: done)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(app.today.clips) of \(app.goal.clips) clips today")
        .accessibilityIdentifier("today-ring")
    }
}

/// A sticker slapped onto the feed: every fifth clip in a session, the daily goal, and the firsts.
/// It drops in from above its size with an overshoot, a shine sweeps across once, ¡ and ! fly out
/// and the phone thumps; the daily goal comes down like a stamp and the first save peels on from a
/// corner. It leaves on its own after a beat. Reduce Motion keeps the sticker and the haptic and
/// drops the movement. No sound.
struct CelebrationStamp: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: AppModel.Celebration?
    @State private var landed = false
    @State private var squash = false
    @State private var shine: CGFloat = 0
    @State private var burst = 0
    @State private var flash = 0

    var body: some View {
        ZStack {
            if let shown {
                VStack(spacing: 14) {
                    sticker(shown)
                    VStack(spacing: 4) {
                        Text(shown.award.name)
                            .font(.system(size: 22, weight: .bold))
                        Text(shown.award.line(count: shown.count))
                            .font(.system(size: 15, weight: .semibold))
                            .opacity(0.92)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 320)
                        if shown.isNew {
                            Text("Added to your stickers")
                                .font(.system(size: 13, weight: .medium))
                                .opacity(0.8)
                                .padding(.top, 2)
                        }
                    }
                    .foregroundStyle(LBColor.text)
                    .shadow(color: .black.opacity(0.6), radius: 8, y: 1)
                    .opacity(landed ? 1 : 0)
                    .offset(y: landed || reduceMotion ? 0 : 8)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Sticker: \(shown.award.name). \(shown.award.line(count: shown.count))")
                .accessibilityIdentifier("sticker-\(shown.award.rawValue)")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // In the band between the "That word again" badge and the subtitles, covering neither.
        .offset(y: -84)
        .heatFlash(trigger: flash)
        .allowsHitTesting(false)
        .onChange(of: app.celebration) { _, new in
            guard let new else { return }
            Task { await play(new) }
        }
        .task {
            // Stills and recordings: land one sticker a few seconds in, after the day banner.
            guard let award = app.options.sticker else { return }
            try? await Task.sleep(for: .seconds(3.6))
            app.earn(award, count: app.options.stickerCount)
        }
    }

    private func sticker(_ shown: AppModel.Celebration) -> some View {
        let size: CGFloat = shown.award.isBig ? 160 : 153
        let style = Arrival(shown.award)
        return Sticker(award: shown.award, count: shown.count, size: size, shine: shine)
            .scaleEffect(x: squash ? 1.07 : 1, y: squash ? 0.93 : 1, anchor: .bottom)
            .scaleEffect(reduceMotion || landed ? 1 : style.fromScale)
            .rotationEffect(.degrees(reduceMotion || landed ? 0 : style.fromTilt))
            .rotation3DEffect(.degrees(reduceMotion || landed ? 0 : style.peel), axis: (x: 1, y: -1, z: 0),
                              anchor: .topLeading, perspective: 0.6)
            .offset(y: reduceMotion || landed ? 0 : style.fromY)
            .opacity(landed ? 1 : 0)
            .bangBurst(trigger: burst, pieces: shown.award.isBig ? 30 : 18, reach: shown.award.isBig ? 220 : 160)
    }

    private func play(_ celebration: AppModel.Celebration) async {
        if celebration.delay > .zero { try? await Task.sleep(for: celebration.delay) }
        guard app.celebration?.id == celebration.id else { return }
        landed = false
        squash = false
        shine = 0
        shown = celebration
        try? await Task.sleep(for: .milliseconds(30))
        let style = Arrival(celebration.award)
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : style.spring) { landed = true }
        // The hit: when the sticker meets the glass, not when it starts moving.
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 110))
        haptic(celebration.award)
        burst += 1
        if celebration.award.isBig { flash += 1 }
        if style.stamps, !reduceMotion {
            withAnimation(.easeOut(duration: 0.07)) { squash = true }
            try? await Task.sleep(for: .milliseconds(70))
            withAnimation(.spring(response: 0.28, dampingFraction: 0.5)) { squash = false }
        }
        if !reduceMotion { withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.6)) { shine = 1 } }
        try? await Task.sleep(for: .milliseconds(celebration.award.isBig || celebration.isNew ? 2100 : 1500))
        guard shown?.id == celebration.id else { return }
        withAnimation(LBMotion.leave) { landed = false }
        try? await Task.sleep(for: .milliseconds(180))
        if shown?.id == celebration.id { shown = nil }
    }

    private func haptic(_ award: Award) {
        switch award {
        case .threeDays, .sevenDays: Haptics.streak()
        case .twentyFiveInARow, .dailyGoal, .firstCatch: Haptics.caught()
        default: Haptics.bang()
        }
    }

    /// Where each sticker comes from. Most slap down from above their size; the goal drops like a
    /// stamp and squashes once; the first save peels on from its top corner.
    private struct Arrival {
        var fromScale: CGFloat = 1.5
        var fromTilt: Double = -14
        var fromY: CGFloat = 0
        var peel: Double = 0
        var stamps = false
        /// Andreas's tuning from the picker: stiffness 280, damping 19.
        var spring = Animation.interpolatingSpring(mass: 1, stiffness: 280, damping: 19)

        init(_ award: Award) {
            switch award {
            case .dailyGoal:
                fromScale = 1.3
                fromTilt = 0
                fromY = -60
                stamps = true
                spring = .spring(response: 0.22, dampingFraction: 0.9)
            case .firstSave:
                fromScale = 1.05
                fromTilt = 4
                peel = 75
                spring = .spring(response: 0.4, dampingFraction: 0.62)
            case .twentyFiveInARow, .sevenDays:
                fromScale = 1.8
                fromTilt = -24
                spring = .interpolatingSpring(mass: 1, stiffness: 300, damping: 15)
            case .tenInARow:
                fromTilt = 14
            default:
                break
            }
        }
    }
}
