import SwiftUI

struct NewVisionView: View {
    var initialTitle: String? = nil
    var initialEmoji: String? = nil
    var autoFocusEmoji: Bool = false

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var supabaseManager: SupabaseManager

    @State private var titleText: String = ""
    @State private var frequencyText: String = "Daily"
    @State private var goalText: String = "1 Session"
    @State private var goalValue: Int = 1
    @State private var goalUnit: String = ""
    @State private var timeText: String = "Not sure yet"
    @State private var showDayPicker: Bool = false
    @State private var selectedDays: Set<Int> = []
    @State private var showGoalPicker: Bool = false
    @State private var showTimePicker: Bool = false
    @State private var pickSpecificTime: Bool = false
    @State private var selectedTime: Date = Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var selectedEmoji: String = "🍀"
    @State private var emojiDraft: String = ""
    @FocusState private var emojiFocused: Bool
    @State private var showEmojiIME: Bool = false
    @State private var capturedEmoji: String? = nil

    @State private var isSaving: Bool = false
    @State private var saveError: String? = nil

    private let rowIconColor: Color = .white

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 40.0) {
                // Top icon with blurred clovers behind
                VStack(spacing: 0.0) {
                    VStack(spacing: 0.0) {
                        Text(selectedEmoji)
                            .font(.system(size: 40.0))
                            .foregroundStyle(.primary)
                    }
                    .padding(12.0)
                    .frame(width: 100.0, height: 100.0)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))
                    .zIndex(10.0)
                }
                .frame(maxWidth: .infinity)
                .background(alignment: .top) {
                    ZStack(alignment: .top) {
                        Text(selectedEmoji)
                            .font(.system(size: 30.0))
                            .foregroundStyle(.primary)
                            .blur(radius: 3.0)
                            .opacity(0.5)
                            .offset(x: -160.0, y: 6.0)
                        Text(selectedEmoji)
                            .font(.system(size: 48.0))
                            .foregroundStyle(.primary)
                            .blur(radius: 16.0)
                            .offset(x: 22.0, y: 21.0)
                        Text(selectedEmoji)
                            .font(.system(size: 31.0))
                            .foregroundStyle(.primary)
                            .blur(radius: 24.0)
                            .offset(x: -38.0, y: 48.0)
                        Text(selectedEmoji)
                            .font(.system(size: 30.0))
                            .foregroundStyle(.primary)
                            .blur(radius: 2.0)
                            .opacity(0.2)
                            .offset(x: 151.0, y: 45.0)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    // Prefer emoji-only IME when available
                    capturedEmoji = nil
                    showEmojiIME = true
                }

                // Title placeholder
                TextField("Untitled", text: $titleText, prompt: Text("Untitled").foregroundStyle(Color(.systemGray3)))
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .textInputAutocapitalization(.words)
                    .disableAutocorrection(true)

                // Rows
                VStack(alignment: .leading, spacing: 24.0) {
                    Button {
                        showDayPicker = true
                    } label: {
                        row(icon: "repeat", title: "Frequency", value: frequencySummary())
                    }
                    .buttonStyle(.plain)
                    Button { showGoalPicker = true } label: {
                        row(icon: "dot.scope", title: "Goal", value: goalSummary())
                    }
                    .buttonStyle(.plain)
                    Button { showTimePicker = true } label: {
                        row(icon: "clock.fill", title: "Time", value: timeSummary())
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16.0)
            .padding(.top, 40.0)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            // Bottom pinned gradient + Done button
            VStack {
                Spacer()
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 200)
                    .overlay(
                        Button(action: { saveVision() }) {
                            Text(isSaving ? "Saving…" : "Done")
                                .font(.headline)
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .padding(.horizontal, 16)
                        }
                        .disabled(isSaving || titleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .opacity((isSaving || titleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) ? 0.7 : 1)
                        .padding(.bottom, 44)
                    )
            }
            .ignoresSafeArea()
        }
        .navigationTitle("New Vision")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showDayPicker) {
            DayPickerSheet(selected: $selectedDays)
        }
        .sheet(isPresented: $showGoalPicker) {
            GoalPickerSheet(value: $goalValue, unit: $goalUnit)
        }
        .sheet(isPresented: $showTimePicker) {
            VisionTimePickerSheet(pickSpecific: $pickSpecificTime, date: $selectedTime)
        }
        // Hidden emoji input to bring up system keyboard
        .overlay(alignment: .bottom) {
            // Emoji-only keyboard (UIKit backed)
            EmojiKeyboardTextField(capturedEmoji: $capturedEmoji, isFirstResponder: $showEmojiIME)
                .frame(width: 1, height: 1)
                .opacity(0.01)
        }
        .onAppear {
            if let e = initialEmoji, !e.isEmpty { selectedEmoji = e }
            if titleText.isEmpty, let t = initialTitle, !t.isEmpty { titleText = t }
            if autoFocusEmoji {
                DispatchQueue.main.async {
                    capturedEmoji = nil
                    showEmojiIME = true
                }
            }
        }
        .onChange(of: capturedEmoji) { newValue in
            if let e = newValue, !e.isEmpty { selectedEmoji = e }
        }
        .alert("Error", isPresented: .constant(saveError != nil), actions: {
            Button("OK") { saveError = nil }
        }, message: {
            Text(saveError ?? "")
        })
    }

    private func row(icon: String, title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 8.0) {
            HStack(alignment: .top, spacing: 8.0) {
                Image(systemName: icon)
                    .font(.system(size: 20.0))
                    .frame(width: 24.0, height: 24.0)
                Text(title)
                    .font(.system(.title3))
                    .foregroundStyle(.white)
            }
            .clipped()
            Spacer()
            HStack(alignment: .top, spacing: 8.0) {
                Text(value)
                    .font(.system(.title3))
                    .foregroundStyle(.secondary)
                    .frame(height: 24.0, alignment: .top)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 22.0, weight: .semibold))
                    .imageScale(.small)
                    .foregroundStyle(.secondary)
                    .frame(width: 24.0, height: 24.0)
            }
            .clipped()
        }
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private func frequencySummary() -> String {
        let weekdays: Set<Int> = [1,2,3,4,5]
        let weekends: Set<Int> = [6,7]

        if selectedDays.isEmpty { return "None" }
        if selectedDays.count == 7 { return "Daily" }
        if selectedDays == weekdays { return "Weekdays" }
        if selectedDays == weekends { return "Weekends" }
        if selectedDays.count == 1 { return "Weekly" }
        return "Custom"
    }

    private func goalSummary() -> String {
        let unitLabel = goalUnit.isEmpty ? "Rep" : goalUnit
        return "\(goalValue) \(unitLabel)"
    }

    private func timeSummary() -> String {
        if !pickSpecificTime { return "Not sure yet" }
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: selectedTime)
    }

    private func firstEmoji(in s: String) -> String? {
        for ch in s { if ch.unicodeScalars.contains(where: { $0.properties.isEmoji || $0.properties.isEmojiPresentation }) { return String(ch) } }
        return nil
    }

    private func computeFrequencyTypeAndDays() -> (String, [Int]) {
        let weekdays: Set<Int> = [1,2,3,4,5]
        let weekends: Set<Int> = [6,7]
        if selectedDays.isEmpty { return ("none", []) }
        if selectedDays.count == 7 { return ("daily", Array(1...7)) }
        if selectedDays == weekdays { return ("weekdays", Array(weekdays).sorted()) }
        if selectedDays == weekends { return ("weekends", [6,7]) }
        if selectedDays.count == 1 { return ("weekly", Array(selectedDays).sorted()) }
        return ("custom", Array(selectedDays).sorted())
    }

    private func saveVision() {
        guard !isSaving else { return }
        guard let uid = supabaseManager.currentUser?.id else { saveError = "Please sign in first."; return }
        let trimmedTitle = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { saveError = "Title is required."; return }

        let (freq, daysArr) = computeFrequencyTypeAndDays()
        let timeForDb: String? = pickSpecificTime ? {
            let f = DateFormatter(); f.dateFormat = "HH:mm:ss"; return f.string(from: selectedTime)
        }() : nil

        var model = VisionModel(
            id: nil,
            user_id: uid,
            created_at: nil,
            identity: "habit",
            action: trimmedTitle,
            days: daysArr.isEmpty ? nil : daysArr,
            reminder_on: pickSpecificTime,
            reminder_at: timeForDb,
            title: trimmedTitle,
            emoji: selectedEmoji,
            goal_value: goalValue,
            goal_unit: goalUnit.isEmpty ? "Rep" : goalUnit,
            frequency_type: freq
        )

        isSaving = true
        Task {
            do {
                _ = try await VisionManager.createVision(client: supabaseManager.client, model: model)
                await MainActor.run {
                    isSaving = false
                    NotificationCenter.default.post(name: NSNotification.Name("VisionCreated"), object: nil)
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    isSaving = false
                    saveError = error.localizedDescription
                }
            }
        }
    }
}

#Preview {
    NavigationStack { NewVisionView() }
}
