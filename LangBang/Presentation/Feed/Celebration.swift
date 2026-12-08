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

/// The big moment over the feed: every fifth clip in a session, and louder when the day's goal is
/// reached. A stamp springs in, ¡ and ! fly out, the edges flush red, the phone thumps, and it
/// leaves on its own after a beat. Reduce Motion keeps the stamp and drops the movement.
struct CelebrationStamp: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: AppModel.Celebration?
    @State private var landed = false

    var body: some View {
        ZStack {
            if let shown {
                VStack(spacing: 4) {
                    Text(headline(shown.kind))
                        .font(.system(size: 56, weight: .heavy))
                        .foregroundStyle(LBColor.text)
                    Text(detail(shown.kind))
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(LBColor.text.opacity(0.9))
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 18)
                .background(goal(shown.kind) ? LBColor.accent : .black.opacity(0.55),
                            in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .scaleEffect(reduceMotion ? 1 : (landed ? 1 : 0.6))
                .rotationEffect(.degrees(reduceMotion || landed ? -3 : -12))
                .opacity(landed ? 1 : 0)
                .bangBurst(trigger: shown.id, pieces: goal(shown.kind) ? 34 : 22, reach: goal(shown.kind) ? 230 : 170)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("celebration")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .offset(y: -120)
        .allowsHitTesting(false)
        .onChange(of: app.celebration) { _, new in
            guard let new else { return }
            play(new)
        }
    }

    private func play(_ celebration: AppModel.Celebration) {
        landed = false
        shown = celebration
        if goal(celebration.kind) { Haptics.caught() } else { Haptics.bang() }
        Task {
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) { landed = true }
            try? await Task.sleep(for: .milliseconds(goal(celebration.kind) ? 1900 : 1300))
            guard shown?.id == celebration.id else { return }
            withAnimation(LBMotion.leave) { landed = false }
            try? await Task.sleep(for: .milliseconds(180))
            if shown?.id == celebration.id { shown = nil }
        }
    }

    private func goal(_ kind: AppModel.Celebration.Kind) -> Bool {
        if case .goal = kind { true } else { false }
    }

    private func headline(_ kind: AppModel.Celebration.Kind) -> String {
        switch kind {
        case .streakOfClips(let count): "¡\(count)!"
        case .goal: "¡Done!"
        }
    }

    private func detail(_ kind: AppModel.Celebration.Kind) -> String {
        switch kind {
        case .streakOfClips: "clips in a row"
        case .goal(let count): "\(count) clips today, goal reached"
        }
    }
}
