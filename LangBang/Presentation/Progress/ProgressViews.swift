import SwiftUI

// Progress: a big number, the week as a strip of days with each run
// joined into one pill, and a month calendar behind it. Days are celebrated when they're done and
// never threatened: a missed day starts a new count, with no freezes and no warnings.
// Red marks one thing at rest, today's stamp once today counts.

/// The top of Your progress: days in a row, this week, and today against the daily goal.
struct StreakCard: View {
    @Environment(AppModel.self) private var app
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Flame(lit: app.streak > 0 && app.today.clips > 0)
                        .frame(width: 32, height: 42)
                    if app.streak > 1 {
                        Text("\(app.streak) days in a row")
                            .font(.system(size: 26, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(LBColor.text)
                    } else {
                        StreakHeadline(streak: app.streak, size: 44)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(LBColor.textMuted)
                }
                if app.streak > 0, app.today.clips == 0 {
                    Text("Watch a bang and today counts too.")
                        .font(LBFont.body)
                        .foregroundStyle(LBColor.textMuted)
                        .padding(.top, -10)
                }
                WeekStrip(days: app.practisedDays)
                DailyRounds(done: app.today.rounds, goal: app.goal.rounds)
            }
            .padding(18)
            .background(LBColor.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LBColor.hairline))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PressStyle(scale: 0.98))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows every day you watched")
        .accessibilityIdentifier("streak-card")
    }
}

/// "12 / days in a row", or "Day one" for a first day, since one of a thing shows no count.
struct StreakHeadline: View {
    let streak: Int
    var size: CGFloat = 52

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch streak {
            case 0:
                Text("No days yet")
                    .font(.system(size: size * 0.5, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                Text("Any day you watch a bang counts.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(LBColor.textMuted)
            case 1:
                Text("Day one")
                    .font(.system(size: size * 0.62, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                Text("Your first day counts")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(LBColor.textMuted)
            default:
                Text("\(streak)")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("days in a row")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(LBColor.textMuted)
            }
        }
        .accessibilityIdentifier("streak-count")
    }
}

/// This week, a column per day. Days done sit in one white pill per run, today's stamp is red once
/// today counts, and a dashed ring waits on today until then.
struct WeekStrip: View {
    let days: Set<String>
    var cell: CGFloat = 36
    var showsLetters = true

    private let calendar = Calendar.current

    var body: some View {
        let week = PracticeCalendar.week(of: .now)
        let done = week.map { days.contains(PracticeCalendar.key($0)) }
        VStack(spacing: 8) {
            if showsLetters {
                HStack(spacing: 0) {
                    ForEach(week, id: \.self) { date in
                        Text(date.formatted(.dateTime.weekday(.narrow)))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(calendar.isDateInToday(date) ? LBColor.text : LBColor.textMuted)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            HStack(spacing: 0) {
                ForEach(Array(week.enumerated()), id: \.offset) { index, date in
                    DayDot(date: date, done: done[index], size: cell)
                        .frame(maxWidth: .infinity)
                }
            }
            .background { RunPills(done: done, height: cell) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This week: \(done.filter { $0 }.count) of 7 days watched")
    }
}

/// One pill behind each run of days done in a row of seven.
private struct RunPills: View {
    let done: [Bool]
    let height: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width / CGFloat(done.count)
            ForEach(runs, id: \.lowerBound) { run in
                Capsule()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: CGFloat(run.count) * width - 4, height: height)
                    .offset(x: CGFloat(run.lowerBound) * width + 2, y: (proxy.size.height - height) / 2)
            }
        }
    }

    private var runs: [Range<Int>] {
        var result: [Range<Int>] = []
        var start: Int?
        for (index, isDone) in done.enumerated() {
            if isDone, start == nil { start = index }
            if !isDone, let open = start { result.append(open..<index); start = nil }
        }
        if let open = start { result.append(open..<done.count) }
        return result
    }
}

private struct DayDot: View {
    let date: Date
    let done: Bool
    let size: CGFloat

    var body: some View {
        let number = Calendar.current.component(.day, from: date)
        let isToday = Calendar.current.isDateInToday(date)
        ZStack {
            if isToday && done {
                Circle().fill(LBColor.accent)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(LBColor.onAccent)
            } else {
                if isToday {
                    Circle().strokeBorder(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                }
                Text("\(number)")
                    .font(.system(size: size * 0.42, weight: done ? .semibold : .regular))
                    .foregroundStyle(done || isToday ? LBColor.text : LBColor.textMuted)
                    .monospacedDigit()
            }
        }
        .frame(width: size, height: size)
    }
}

/// Rounds are countable. Reserve the progress bar for EXP, which can span hundreds of points.
private struct DailyRounds: View {
    let done: Int
    let goal: Int

    var body: some View {
        HStack(spacing: 8) {
            if done >= goal {
                Text("\(DailyGoal.count(done)) today")
                Spacer(minLength: 0)
                Label("Goal met", systemImage: "checkmark")
                    .foregroundStyle(LBColor.textMuted)
            } else if done == 0 {
                Text("Today's goal is \(DailyGoal.count(goal))")
                    .foregroundStyle(LBColor.textMuted)
            } else {
                Text("\(done) of \(DailyGoal.count(goal)) today")
            }
        }
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(LBColor.text)
        .monospacedDigit()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("goal-line")
    }
}

/// Seeing a word and recalling it in a check are different achievements.
struct KnowStats: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let next = app.expLevel + 1
        let cards = app.collection.prefix(3)
        VStack(spacing: 16) {
            VStack(spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Level \(app.expLevel)")
                        .font(.system(size: 17, weight: .semibold))
                    Spacer()
                    Text("\(Exp.threshold(next) - app.exp) EXP to level \(next)")
                        .font(LBFont.body)
                        .foregroundStyle(LBColor.textMuted)
                }
                .monospacedDigit()
                FrostTrack(progress: app.expProgress, trigger: app.exp)
                    .frame(height: LBLayout.trackHeight)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 18)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("progress-level")
            HStack(spacing: 0) {
                Stat(value: app.wordsSeen, label: app.wordsSeen == 1 ? "Word seen" : "Words seen", id: "stat-seen")
                Stat(value: app.wordsRecalled, label: app.wordsRecalled == 1 ? "Word recalled" : "Words recalled", id: "stat-recalled")
                Stat(value: app.minutesListened, label: app.minutesListened == 1 ? "Minute listened" : "Minutes listened",
                     id: "stat-minutes")
            }
            NavigationLink {
                YourWordsView(app: app)
            } label: {
                HStack(spacing: 10) {
                    if !cards.isEmpty {
                        HStack(spacing: -6) {
                            ForEach(cards) { entry in
                                WordStamp(wordID: entry.id, content: app.card(for: entry.id))
                                    .environment(\.wordJourney, nil)
                                    .scaleEffect(0.75)
                                    .frame(width: 24, height: 34)
                            }
                        }
                    }
                    Text("Your cards").font(.system(size: 16, weight: .semibold))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(LBColor.textMuted)
                }
                .foregroundStyle(LBColor.text)
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("progress-cards")
        }
        .padding(.vertical, 16)
        .background(LBColor.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LBColor.hairline))
    }

    private struct Stat: View {
        let value: Int
        let label: String
        let id: String

        var body: some View {
            VStack(spacing: 4) {
                Text("\(value)")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(LBColor.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(id)
        }
    }
}

/// Every day watched: the run, the longest run, and a month calendar.
struct DaysSheet: View {
    @Environment(AppModel.self) private var app
    @State private var month = Date.now

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                StreakHeadline(streak: app.streak, size: 64)
                    .padding(.top, 28)
                HStack(spacing: 0) {
                    fact(app.longestStreak == 1 ? "One day" : "\(app.longestStreak) days", "Longest run")
                    fact("\(app.practisedDays.count)", app.practisedDays.count == 1 ? "Day watched" : "Days watched")
                    fact("\(app.minutesListened)", "Minutes listened")
                }
                MonthCalendar(month: $month, days: app.practisedDays)
                Text("Any day you watch a bang counts. A run that stops just starts again from one.")
                    .font(LBFont.body)
                    .foregroundStyle(LBColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .background(LBColor.ink.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("days-sheet")
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(LBColor.text)
                .monospacedDigit()
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(LBColor.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A month of days, runs joined into pills row by row, with the month's count in the header.
private struct MonthCalendar: View {
    @Binding var month: Date
    let days: Set<String>
    private let calendar = Calendar.current

    var body: some View {
        let rows = weeks
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(month.formatted(.dateTime.month(.wide).year()))
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                    Text(countLine)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(LBColor.textMuted)
                }
                Spacer()
                monthButton("chevron.left", label: "Previous month", by: -1)
                monthButton("chevron.right", label: "Next month", by: 1)
                    .disabled(calendar.isDate(month, equalTo: .now, toGranularity: .month))
            }
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { index in
                    Text(weekdayLetter(index))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(LBColor.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 8) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, week in
                    let done = week.map { $0.map { days.contains(PracticeCalendar.key($0)) } ?? false }
                    HStack(spacing: 0) {
                        ForEach(Array(week.enumerated()), id: \.offset) { index, date in
                            Group {
                                if let date { DayDot(date: date, done: done[index], size: 38) } else { Color.clear }
                            }
                            .frame(maxWidth: .infinity, minHeight: 38)
                        }
                    }
                    .background { RunPills(done: done, height: 38) }
                }
            }
        }
        .padding(18)
        .background(LBColor.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LBColor.hairline))
        .animation(LBMotion.arrive, value: month)
    }

    private var countLine: String {
        let count = days.compactMap { PracticeCalendar.date(for: $0) }
            .filter { calendar.isDate($0, equalTo: month, toGranularity: .month) }.count
        switch count {
        case 0: return "No days yet this month"
        case 1: return "One day this month"
        default: return "\(count) days this month"
        }
    }

    /// The month as rows of seven, with nil before the first and after the last day.
    private var weeks: [[Date?]] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let lead = (calendar.component(.weekday, from: interval.start) - calendar.firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: lead)
        cells += (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
        cells += Array(repeating: nil, count: (7 - cells.count % 7) % 7)
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
    }

    private func weekdayLetter(_ index: Int) -> String {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return symbols[(calendar.firstWeekday - 1 + index) % 7]
    }

    private func monthButton(_ symbol: String, label: String, by step: Int) -> some View {
        Button {
            month = calendar.date(byAdding: .month, value: step, to: month) ?? month
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LBColor.text)
                .frame(width: 36, height: 36)
                .background(Color.white.opacity(0.08), in: Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}

/// Drops in from the top when the first clip of a new day plays: the count, the week, and today's
/// stamp turning red with a burst and the streak buzz. While a card, a check or the round end has the
/// stage it waits, and drops in over the next clip. Plays once, then leaves on its own.
struct DayStartBanner: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: AppModel.DayStart?
    /// A day start that came while a card, a check or the round end had the stage.
    @State private var waiting: AppModel.DayStart?
    @State private var stamped = 0

    var body: some View {
        ZStack(alignment: .top) {
            if let shown, app.feed?.dictionaryExpanded != true {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        // Lights as today's stamp turns red and burns while the banner is up.
                        Flame(lit: stamped > 0, burning: stamped > 0)
                            .frame(width: 34, height: 44)
                        Text(shown.streak == 1 ? "Day one" : "\(shown.streak) days in a row")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(LBColor.text)
                            .monospacedDigit()
                        Spacer(minLength: 8)
                        Text("Today counts")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(LBColor.textMuted)
                    }
                    WeekStrip(days: stamped > 0 ? app.practisedDays : app.practisedDays.subtracting([PracticeCalendar.key(.now)]),
                              cell: 32, showsLetters: false)
                        .bangBurst(trigger: stamped, pieces: 12, reach: 70)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(LBColor.inkRaised, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.12)))
                .padding(.horizontal, DSSpacing.screenPadding)
                .padding(.top, 2)
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(shown.streak == 1 ? "Day one. Today counts." : "\(shown.streak) days in a row. Today counts.")
                .accessibilityIdentifier("day-banner")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
        .onChange(of: app.dayStart) { _, start in
            guard let start else { return }
            app.dayStart = nil
            if app.stageTaken {
                waiting = start
                app.bannerWaiting = true
            } else {
                show(start)
            }
        }
        .onChange(of: app.stageTaken) { _, taken in
            guard !taken, let start = waiting else { return }
            waiting = nil
            show(start)
        }
    }

    private func show(_ start: AppModel.DayStart) {
        app.bannerUp = true
        app.bannerWaiting = false
        stamped = 0
        withAnimation(LBMotion.arrive) { shown = start }
        Task {
            try? await Task.sleep(for: .milliseconds(420))
            withAnimation(LBMotion.pop) { stamped = 1 }
            Haptics.streak()
            try? await Task.sleep(for: .milliseconds(2600))
            withAnimation(LBMotion.leave) { shown = nil }
            try? await Task.sleep(for: .milliseconds(200))
            app.bannerUp = false
        }
    }
}

/// The feed and Settings share one view of the learner's progress.
struct ProgressPage: View {
    @Environment(AppModel.self) private var app
    @State private var showDays = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                StreakCard { showDays = true }
                KnowStats()
                StickerShelf()
            }
            .padding(.horizontal, DSSpacing.screenPadding)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .background { ProgressGlass().ignoresSafeArea() }
        .navigationTitle("Your progress")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showDays) { DaysSheet() }
        .task {
            // A sheet asked for while the page is still appearing is dropped, so wait a beat.
            try? await Task.sleep(for: .milliseconds(400))
            if app.options.openDays { showDays = true }
        }
    }
}

/// Keep the refraction behind the title so text and tap targets stay sharp.
struct ProgressGlass: View {
    @Environment(\.cardsStill) private var still
    @State private var appeared = false

    var body: some View {
        LBColor.ink.overlay(alignment: .top) {
            Color.clear.keyframeAnimator(initialValue: CGFloat(0), trigger: appeared) { [still] _, phase in
                Rectangle().fill(ShaderLibrary.progressGlass(.boundingRect, .float(still ? 1 : phase)))
            } keyframes: { _ in
                CubicKeyframe(1, duration: 0.72)
            }
            .frame(height: 176)
            .onAppear { if !still { appeared = true } }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

enum StudyDrawer: String, Identifiable {
    case progress, cards
    var id: String { rawValue }
}

struct ProgressSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let section: StudyDrawer

    var body: some View {
        NavigationStack {
            Group {
                switch section {
                case .progress: ProgressPage()
                case .cards: YourWordsView(app: app)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(section == .cards ? "Close cards" : "Close progress", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(LBColor.text)
                        .accessibilityIdentifier(section == .cards ? "close-words" : "close-progress")
                }
            }
        }
        .tint(.white)
        .presentationDetents([.height(650), .large])
        .presentationBackground(LBColor.ink)
        .presentationDragIndicator(.visible)
    }
}
