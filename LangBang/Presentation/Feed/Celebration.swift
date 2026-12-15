import SwiftUI

/// A sticker slapped onto the feed: every fifth clip in a session, the daily goal, and the firsts.
/// It drops in from above its size with an overshoot, a shine sweeps across once, ¡ and ! fly out
/// and the phone thumps; the daily goal comes down like a stamp and the first round peels on from a
/// corner. It leaves on its own after a beat. Reduce Motion keeps the sticker and the haptic and
/// drops the movement. No sound.
///
/// Stickers queue and land one at a time, and only on a clip: while a card, a check, the round end
/// or the day banner has the stage, or the learner is on another tab, they wait. The feed dims
/// behind them, and they sit between the right rail's edges so their lines never run under it.
struct CelebrationStamp: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var reduceMotion
    @State private var shown: AppModel.Celebration?
    @State private var landed = false
    @State private var squash = false
    @State private var shine: CGFloat = 0
    @State private var burst = 0
    @State private var flash = 0
    @State private var queue: [AppModel.Celebration] = []
    @State private var playing = false

    var body: some View {
        ZStack {
            // The feed dims while a sticker is up, so the sticker and its words never read on top of
            // the subtitles or the clip's own captions.
            LBColor.ink
                .opacity(shown != nil && landed ? 0.78 : 0)
                .ignoresSafeArea()
                .accessibilityHidden(true)
            stamp
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // In the band between the "That word again" badge and the subtitles.
                .offset(y: -84)
        }
        .heatFlash(trigger: flash)
        .allowsHitTesting(false)
        .onChange(of: app.celebration) { _, new in
            guard let new else { return }
            Task {
                if new.delay > .zero { try? await Task.sleep(for: new.delay) }
                queue.append(new)
                next()
            }
        }
        .onChange(of: free) { _, _ in next() }
        .task {
            // Stills and recordings: land one sticker a few seconds in, after the day banner.
            guard let award = app.options.sticker else { return }
            try? await Task.sleep(for: .seconds(3.6))
            app.earn(award, count: app.options.stickerCount)
        }
    }

    @ViewBuilder private var stamp: some View {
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
                .padding(.horizontal, 40)
                .opacity(landed ? 1 : 0)
                .offset(y: landed || reduceMotion ? 0 : 8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sticker: \(shown.award.name). \(shown.award.line(count: shown.count))")
            .accessibilityIdentifier("sticker-\(shown.award.rawValue)")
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
            .background {
                if burst > 0 && !reduceMotion {
                    FrostBurst(seed: burst, pieces: shown.award.isBig ? 30 : 20,
                               reach: shown.award.isBig ? 210 : 170, protectsCaption: true)
                        .id(burst)
                }
            }
    }

    /// Nothing else has the feed: no card, check or round end, no day banner, on the Watch tab.
    private var free: Bool { !app.stageTaken && !app.bannerUp && !app.bannerWaiting }

    /// Lands the next waiting sticker, if the stage is free and none is playing.
    private func next() {
        guard !playing, free, !queue.isEmpty else { return }
        let celebration = queue.removeFirst()
        playing = true
        Task {
            await play(celebration)
            playing = false
            // A beat between two stickers, so the second reads as its own moment.
            try? await Task.sleep(for: .milliseconds(250))
            next()
        }
    }

    private func play(_ celebration: AppModel.Celebration) async {
        landed = false
        squash = false
        shine = 0
        burst = 0
        shown = celebration
        try? await Task.sleep(for: .milliseconds(30))
        let style = Arrival(celebration.award)
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : style.spring) { landed = true }
        // The hit: when the sticker meets the glass, not when it starts moving.
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 110))
        haptic(celebration.award)
        if !reduceMotion {
            burst = celebration.id
            if celebration.award.isBig { flash += 1 }
        }
        if style.stamps, !reduceMotion {
            withAnimation(.easeOut(duration: 0.07)) { squash = true }
            try? await Task.sleep(for: .milliseconds(70))
            withAnimation(.spring(response: 0.28, dampingFraction: 0.5)) { squash = false }
        }
        if !reduceMotion { withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.6)) { shine = 1 } }
        try? await Task.sleep(for: .milliseconds(celebration.award.isBig || celebration.isNew ? 2100 : 1500))
        withAnimation(LBMotion.leave) { landed = false }
        try? await Task.sleep(for: .milliseconds(180))
        shown = nil
    }

    private func haptic(_ award: Award) {
        switch award {
        case .threeDays, .sevenDays: Haptics.streak()
        case .twentyFiveInARow, .dailyGoal, .firstCatch: Haptics.levelTop()
        default: Haptics.bang()
        }
    }

    /// Where each sticker comes from. Most slap down from above their size; the goal drops like a
    /// stamp and squashes once; the first round peels on from its top corner.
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
