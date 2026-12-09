import SwiftUI
import UIKit

/// Settings, in TunnelVision's shape: gray section names over grouped cards of rows, one bare gray
/// icon per row. Choices open a page of the same pickable rows onboarding uses; two-way and
/// three-way choices sit inline as a segmented control, and switches are white, not red.
struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var reminderOn = false
    @State private var reminderDenied = false
    @State private var pickingTime = false
    @State private var confirmReset = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SettingsGroup("Learning") {
                    NavRow(icon: "globe", title: "Language", value: app.languageName(app.state.language), id: "settings-language") {
                        LanguagePage()
                    }
                    NavRow(icon: "chart.bar.fill", title: "Level", value: app.level.title, id: "settings-level") {
                        LevelPage()
                    }
                    NavRow(icon: "square.grid.2x2.fill", title: "Topics", value: topicNames, id: "settings-topics") {
                        TopicsPage()
                    }
                    NavRow(icon: "target", title: "Daily goal", value: "\(app.goal.clips) clips", id: "settings-goal") {
                        GoalPage()
                    }
                }

                SettingsGroup("Reminder", footer: reminderFooter) {
                    SwitchRow(icon: "bell.fill", title: "Daily reminder", isOn: $reminderOn, id: "settings-reminder")
                    if let time = app.preferences.reminder {
                        Button { pickingTime = true } label: {
                            RowLabel(icon: "clock.fill", title: "Time", value: time.label, chevron: true)
                        }
                        .buttonStyle(RowPressStyle())
                        .accessibilityIdentifier("settings-reminder-time")
                    }
                    if reminderDenied {
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        } label: {
                            RowLabel(icon: "gear", title: "Open iPhone Settings", chevron: true)
                        }
                        .buttonStyle(RowPressStyle())
                    }
                }

                SettingsGroup("Watching", footer: "Clips start this way. More on a clip still changes it.") {
                    SwitchRow(icon: "forward.fill", title: "Hands-free",
                              isOn: Binding(get: { app.autoplay }, set: { app.setAutoplay($0) }),
                              id: "settings-autoplay")
                    SegmentRow(icon: "captions.bubble.fill", title: "Subtitles",
                               options: [(SubtitleMode.all, "All"), (.japanese, "JP"), (.off, "Off")],
                               selection: Binding(get: { app.subtitleDefault }, set: { app.setSubtitles($0) }),
                               id: "settings-subtitles")
                    SegmentRow(icon: "tortoise.fill", title: "Speed",
                               options: [(false, "1×"), (true, "0.75×")],
                               selection: Binding(get: { app.slowByDefault }, set: { app.setSlowByDefault($0) }),
                               id: "settings-speed")
                    SwitchRow(icon: "hand.tap.fill", title: "Haptics",
                              isOn: Binding(get: { app.preferences.haptics }, set: { app.setHaptics($0) }),
                              id: "settings-haptics")
                }

                SettingsGroup("About") {
                    NavRow(icon: "chart.line.uptrend.xyaxis", title: "Your progress", value: nil, id: "settings-progress") {
                        ProgressPage()
                    }
                    NavRow(icon: "text.book.closed.fill", title: "Sources", value: nil, id: "settings-sources") {
                        SourcesView()
                    }
                    RowLabel(icon: "info.circle.fill", title: "Version", value: version)
                }

                SettingsGroup(footer: "Clears your words, their levels, your EXP and the days you watched. Your settings stay.") {
                    Button { confirmReset = true } label: {
                        RowLabel(icon: "arrow.counterclockwise", title: "Reset progress")
                    }
                    .buttonStyle(RowPressStyle())
                    .accessibilityIdentifier("settings-reset")
                }
            }
            .padding(.horizontal, DSSpacing.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .background(LBColor.ink.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { reminderOn = app.preferences.reminder != nil }
        .onChange(of: reminderOn) { _, on in toggleReminder(on) }
        .sheet(isPresented: $pickingTime) {
            ReminderTimeSheet(time: app.preferences.reminder ?? ReminderTime(hour: 20, minute: 0)) { time in
                app.setReminder(time)
                pickingTime = false
            }
            .presentationDetents([.height(380)])
            .presentationBackground(LBColor.sheet)
        }
        .alert("Reset your progress?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { app.resetProgress() }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text("Your words, their levels, your EXP and your days go. This can't be undone.")
        }
    }

    private var topicNames: String {
        app.topics.compactMap { app.library.topic($0)?.name }.joined(separator: ", ")
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "0.1") (\(info?["CFBundleVersion"] as? String ?? "1"))"
    }

    private var reminderFooter: String {
        if reminderDenied { return "Notifications are off for LangBang. Turn them on in iPhone Settings first." }
        return "One notification a day at this time, when today's clips are ready. Nothing else."
    }

    /// The phone is asked only when the switch goes on. If it says no, the switch goes back off.
    private func toggleReminder(_ on: Bool) {
        guard on != (app.preferences.reminder != nil) else { return }
        guard on else {
            app.setReminder(nil)
            return
        }
        Task {
            if await app.turnOnReminder(at: ReminderTime(hour: 20, minute: 0)) {
                reminderDenied = false
            } else {
                reminderDenied = true
                reminderOn = false
            }
        }
    }
}

// MARK: - Pages

private struct LanguagePage: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ChoicePage(title: "Language", subtitle: "Japanese is live. The rest are on the way.") {
            ForEach(Language.catalogue) { option in
                let live = app.isLive(option)
                SelectRow(selected: app.state.language == option.id, enabled: live,
                          trailingNote: live ? nil : "Soon", identifier: "language-\(option.id)",
                          action: { app.setLanguage(option.id) }) {
                    GlyphTile(glyph: String(option.native.prefix(2)))
                } label: { Text(option.name) } detail: { Text(option.native) }
            }
        }
    }
}

private struct LevelPage: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ChoicePage(title: "Level", subtitle: "This sets how much help the subtitles give.") {
            ForEach(Level.allCases) { option in
                SelectRow(selected: app.level == option, identifier: "level-\(option.rawValue)",
                          action: { withAnimation(LBMotion.press) { app.setLevel(option) } }) {
                    GlyphTile(symbol: option.icon)
                } label: { Text(option.title) } detail: { Text(option.detail) }
            }
        }
    }
}

private struct TopicsPage: View {
    @Environment(AppModel.self) private var app
    @State private var picked: [String] = []

    var body: some View {
        ChoicePage(title: "Topics", subtitle: "Pick one or two. The feed starts over with them.") {
            TopicList(picked: $picked)
        }
        .onAppear { picked = app.topics }
        .onChange(of: picked) { _, now in if !now.isEmpty, now != app.topics { app.setTopics(now) } }
    }
}

private struct GoalPage: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ChoicePage(title: "Daily goal", subtitle: "Small and every day beats long and once a week.") {
            ForEach(DailyGoal.allCases) { option in
                SelectRow(selected: app.goal == option, identifier: "goal-\(option.rawValue)",
                          action: { withAnimation(LBMotion.press) { app.setGoal(option) } }) {
                    GlyphTile(symbol: option.icon)
                } label: { Text(option.title) } detail: { Text(option.detail) }
            }
        }
    }
}

private struct ChoicePage<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                StepHeading(title: title, subtitle: subtitle)
                VStack(spacing: 10) { content }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 110)
        }
        .scrollIndicators(.hidden)
        .background(LBColor.ink.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A wheel for the reminder's time, as in TunnelVision's first run, with one white pill to keep it.
private struct ReminderTimeSheet: View {
    @State var time: ReminderTime
    let onSave: (ReminderTime) -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Remind me at")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(LBColor.text)
                .padding(.top, 24)
            DatePicker("Reminder time", selection: Binding(get: { time.date }, set: { time = ReminderTime($0) }),
                       displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
            Button("Remind me at \(time.label)") { onSave(time) }
                .buttonStyle(PrimaryPillStyle())
                .padding(.horizontal, 20)
                .accessibilityIdentifier("save-reminder-time")
        }
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Rows

/// A section: its name in the second gray, then one card of rows with hairlines between them.
private struct SettingsGroup<Content: View>: View {
    let title: String?
    let footer: String?
    let content: Content

    init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(LBColor.textMuted)
                    .padding(.horizontal, 4)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if index > 0 {
                            Rectangle().fill(LBColor.hairline).frame(height: 1).padding(.leading, 48)
                        }
                        row
                    }
                }
            }
            .background(LBColor.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            if let footer {
                Text(footer)
                    .font(.system(size: 13))
                    .foregroundStyle(LBColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }
}

/// Icon, title, an optional value in the second gray, an optional chevron.
private struct RowLabel: View {
    let icon: String
    let title: String
    var value: String? = nil
    var chevron = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(LBColor.textMuted)
                .frame(width: 24)
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(LBColor.text)
            Spacer(minLength: 12)
            if let value {
                Text(value)
                    .font(.system(size: 15))
                    .foregroundStyle(LBColor.textMuted)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LBColor.textMuted)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

private struct NavRow<Destination: View>: View {
    let icon: String
    let title: String
    let value: String?
    let id: String
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination) {
            RowLabel(icon: icon, title: title, value: value, chevron: true)
        }
        .buttonStyle(RowPressStyle())
        .accessibilityIdentifier(id)
    }
}

/// A row with a switch on the right. The switch is drawn here: white when on, so red stays for rewards.
private struct SwitchRow: View {
    let icon: String
    let title: String
    @Binding var isOn: Bool
    let id: String

    var body: some View {
        Toggle(isOn: $isOn) {
            RowLabel(icon: icon, title: title)
        }
        .toggleStyle(WhiteSwitchStyle())
        .accessibilityIdentifier(id)
    }
}

private struct WhiteSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 0) {
                configuration.label
                Capsule()
                    .fill(configuration.isOn ? LBColor.text : Color.white.opacity(0.16))
                    .frame(width: 50, height: 30)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? LBColor.ink : LBColor.text)
                            .frame(width: 26, height: 26)
                            .padding(2)
                    }
                    .animation(LBMotion.arrive, value: configuration.isOn)
                    .padding(.trailing, 14)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }
}

/// A row with a small segmented control: the picked segment is the raised white pill.
private struct SegmentRow<Value: Hashable>: View {
    let icon: String
    let title: String
    let options: [(Value, String)]
    @Binding var selection: Value
    let id: String

    var body: some View {
        HStack(spacing: 0) {
            RowLabel(icon: icon, title: title)
            HStack(spacing: 2) {
                ForEach(options, id: \.0) { value, label in
                    let picked = value == selection
                    Button {
                        withAnimation(LBMotion.arrive) { selection = value }
                    } label: {
                        Text(label)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(picked ? LBColor.onPrimary : LBColor.text)
                            .padding(.horizontal, 10)
                            .frame(minWidth: 44, minHeight: 30)
                            .background(picked ? LBColor.primary : .clear, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityAddTraits(picked ? .isSelected : [])
                    .accessibilityIdentifier("\(id)-\(label)")
                }
            }
            .padding(2)
            .background(Color.white.opacity(0.08), in: Capsule())
            .padding(.trailing, 14)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// Rows darken a step while pressed, the way a grouped list does.
private struct RowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.white.opacity(0.06) : .clear)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}
