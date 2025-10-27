import SwiftUI

/// Container for creating a habit with segmented editors (Schedule/Track/Timer).
struct HabitCreationView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: HabitCreationViewModel
    @State private var showVisionPicker: Bool = false

    init(viewModel: HabitCreationViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        ZStack {
            VStack(spacing: 16) {
                Picker("Type", selection: $viewModel.draft.type) {
                    Text("Schedule").tag(HabitType.schedule)
                    Text("Track").tag(HabitType.track)
                    Text("Timer").tag(HabitType.timer)
                }
                .pickerStyle(.segmented)

                nameRow

                Group {
                    switch viewModel.draft.type {
                    case .schedule: ScheduleEditorView(draft: $viewModel.draft)
                    case .track: TrackEditorView(draft: $viewModel.draft)
                    case .timer: TimerEditorView(draft: $viewModel.draft)
                    }
                }

                DayPickerView(selectedDays: $viewModel.draft.selectedDays)

                VisionPickerRow(onTap: { showVisionPicker = true }, value: viewModel.draft.visionTag)
                HealthSyncRow()

                Spacer(minLength: 20)
                Button(action: { Task { if await viewModel.save() { dismiss() } } }) {
                    Text(viewModel.isSaving ? "Saving…" : "Save")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .disabled(!viewModel.isValid || viewModel.isSaving)
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 16)
            .padding(.top, 40)
        }
        .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192))
        .preferredColorScheme(.dark)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .sheet(isPresented: $showVisionPicker) {
            VisionPickerSheet(selection: Binding(get: { viewModel.draft.visionTag }, set: { viewModel.draft.visionTag = $0 }), blockedApps: Binding(get: { viewModel.draft.blockedApps }, set: { viewModel.draft.blockedApps = $0 }))
        }
    }

    private var nameRow: some View {
        HStack(spacing: 0) {
            Text(viewModel.draft.emoji ?? "🔥")
                .font(.system(.title))
                .foregroundStyle(.primary)
            TextField("Habit name", text: Binding(
                get: { viewModel.draft.name },
                set: { viewModel.draft.name = $0 }
            ))
            .font(.system(size: 22, weight: .medium))
            .textInputAutocapitalization(.sentences)
            .foregroundStyle(.white)
            .padding()
            .frame(height: 40)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.clear.glassTint()
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        )
    }
}

// MARK: - Subviews

private extension Color {
    static var tvGlassTint: Color { Color(red: 0.47059, green: 0.47059, blue: 0.50813, opacity: 0.1) }
}

private extension View {
    @ViewBuilder func glassTint() -> some View {
        if #available(iOS 26.0, *) {
            if #available(iOS 18.0, *) {
                self
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
            } else {
                self
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
            }
        } else {
            self.background(.ultraThinMaterial)
        }
    }
}

struct ScheduleEditorView: View {
    @Binding var draft: HabitDraft
    @State private var showFromSheet: Bool = false
    @State private var showToSheet: Bool = false

    var body: some View {
        HStack(spacing: 16) {
            TimelineDots()
            VStack(spacing: 0) {
                HStack { Text("From"); Spacer(); Text(timeText(draft.fromTime) ?? "20:00") }
                    .font(.system(.title3))
                    .foregroundStyle(.primary)
                    .padding(.vertical, 16)
                    .contentShape(Rectangle())
                    .onTapGesture { showFromSheet = true }
                Divider().background(Color.white.opacity(0.2))
                HStack { Text("To"); Spacer(); Text(timeText(draft.toTime) ?? "00:00") }
                    .font(.system(.title3))
                    .foregroundStyle(.primary)
                    .padding(.vertical, 16)
                    .contentShape(Rectangle())
                    .onTapGesture { showToSheet = true }
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(
            Color.clear.glassTint()
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .sheet(isPresented: $showFromSheet) {
            ReminderTimePickerSheet(kind: .from, components: Binding(get: { draft.fromTime }, set: { draft.fromTime = $0; draft.reminderOn = true; draft.reminderAt = $0 }))
                .presentationDetents([.height(320)])
        }
        .sheet(isPresented: $showToSheet) {
            ReminderTimePickerSheet(kind: .to, components: Binding(get: { draft.toTime }, set: { draft.toTime = $0 }))
                .presentationDetents([.height(320)])
        }
    }

    private func timeText(_ components: DateComponents?) -> String? {
        guard let h = components?.hour, let m = components?.minute else { return nil }
        let date = Calendar.current.date(from: DateComponents(hour: h, minute: m)) ?? Date()
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: date)
    }
}

private struct TimelineDots: View {
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "circle.fill")
                .font(.system(size: 10))
                .foregroundStyle(.gray)
                .frame(width: 10, height: 10)
            VStack(spacing: 4) {
                ForEach(0..<6) { _ in
                    Capsule()
                        .fill(Color.gray.opacity(0.6))
                        .frame(width: 1, height: 4)
                }
            }
            Image(systemName: "circle")
                .font(.system(size: 10))
                .foregroundStyle(.gray)
                .frame(width: 10, height: 10)
        }
    }
}

struct TrackEditorView: View {
    @Binding var draft: HabitDraft
    @State private var showUnitMenu: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack { Text("Goal"); Spacer(); Toggle("", isOn: $draft.goalEnabled).labelsHidden() }
                .font(.system(.title3))
                .foregroundStyle(.primary)
                .padding(.vertical, 16)
            Divider().background(Color.white.opacity(0.2))
            HStack(alignment: .center) {
                Text("Amount").font(.system(.title3))
                Spacer()
                TextField("0", text: Binding(
                    get: { String(draft.goalValue ?? 0) },
                    set: { draft.goalValue = Int($0.filter { $0.isNumber }) }
                ))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 60)
                .foregroundStyle(.white)
            }
            .padding(.vertical, 16)
            Divider().background(Color.white.opacity(0.2))
            HStack {
                Text("Unit").font(.system(.title3))
                Spacer()
                Menu {
                    ForEach(HabitUnit.allCases) { unit in
                        Button(unit.rawValue.capitalized) { draft.goalUnit = unit.rawValue }
                    }
                    Divider()
                    Button("Custom…") { /* future: present custom input */ }
                } label: {
                    HStack(spacing: 4) {
                        Text(draft.goalUnit ?? HabitUnit.cups.rawValue).foregroundStyle(.gray)
                        Image(systemName: "chevron.up.chevron.down").foregroundStyle(.gray)
                    }
                }
            }
            .padding(.vertical, 16)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(
            Color.clear.glassTint()
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

struct TimerEditorView: View {
    @Binding var draft: HabitDraft
    @State private var showTimerPicker: Bool = false
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Duration").font(.system(.title3))
                Spacer()
                Button(action: { showTimerPicker = true }) {
                    HStack(spacing: 4) {
                        Text(durationText(draft.durationSeconds ?? 0)).foregroundStyle(.gray)
                        Image(systemName: "chevron.right").foregroundStyle(.gray)
                    }
                }
            }
            .padding(.vertical, 16)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(
            Color.clear.glassTint()
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .sheet(isPresented: $showTimerPicker) {
            TimerDurationPickerSheet(seconds: Binding(get: { draft.durationSeconds }, set: { draft.durationSeconds = $0 }))
                .presentationDetents([.height(320)])
        }
    }

    private func durationText(_ seconds: Int) -> String {
        guard seconds > 0 else { return "Set" }
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        if h > 0 { return "\(h)h \(m)m" }
        return "\(m)m"
    }
}

struct DayPickerView: View {
    @Binding var selectedDays: Set<Int>
    private let labels = ["M","T","W","T","F","S","S"]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack { Text("On these days:").font(.system(.title3)); Spacer(); Text("Every day").font(.system(.callout)).foregroundStyle(.gray) }
            HStack(spacing: 8) {
                ForEach(0..<7) { idx in
                    let day = idx + 1
                    Button(action: { toggle(day) }) {
                        Text(labels[idx]).font(.headline).foregroundStyle(selectedDays.contains(day) ? .black : .white)
                            .frame(width: 40, height: 40)
                            .background(selectedDays.contains(day) ? Color.white : Color.white.opacity(0.15))
                            .clipShape(Circle())
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(
            Color.clear.glassTint()
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func toggle(_ day: Int) { if selectedDays.contains(day) { selectedDays.remove(day) } else { selectedDays.insert(day) } }
}

struct VisionPickerRow: View {
    var onTap: () -> Void
    var value: String?
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Vision").font(.system(.title3))
                Spacer()
                HStack(spacing: 4) {
                    Text(value ?? "None").font(.system(.callout)).foregroundStyle(.gray)
                    Image(systemName: "chevron.right").foregroundStyle(.gray)
                }
            }
            .padding(.vertical, 16)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(
            Color.clear.glassTint()
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onTapGesture { onTap() }
    }
}

struct HealthSyncRow: View { var body: some View { row("Health Sync", value: "No") } }

private func row(_ title: String, value: String) -> some View {
    VStack(spacing: 0) {
        HStack { Text(title).font(.system(.title3)); Spacer(); HStack(spacing: 4) { Text(value).font(.system(.callout)).foregroundStyle(.gray); Image(systemName: "chevron.right").foregroundStyle(.gray) } }
            .padding(.vertical, 16)
    }
    .padding(.horizontal, 16)
    .frame(maxWidth: .infinity)
    .background(
        Color.clear.glassTint()
    )
    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
}

#Preview {
    let vm = HabitCreationViewModel(habitService: HabitService(client: SupabaseManager.shared.client, getCurrentUserId: { SupabaseManager.shared.currentUser?.id }), initial: HabitDraft(name: "Drink water", emoji: "💧", type: .track))
    return NavigationStack { HabitCreationView(viewModel: vm) }.preferredColorScheme(.dark)
}
