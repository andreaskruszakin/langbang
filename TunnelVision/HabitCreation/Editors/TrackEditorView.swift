import SwiftUI

struct TrackEditorView: View {
    @Binding var draft: HabitDraft
    @State private var showUnitMenu: Bool = false
    @State private var useCustomUnit: Bool = false
    @State private var customUnitText: String = ""
    @FocusState private var customUnitFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack { Text("Goal"); Spacer(); Toggle("", isOn: $draft.goalEnabled).labelsHidden().tint(.green) }
                .font(.system(.title3))
                .foregroundStyle(.primary)
                .padding(.vertical, 16)
            Rectangle().fill(Color.white.opacity(0.2)).frame(height: 1)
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
            // Stable divider anchored to Amount row's bottom
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.white.opacity(0.2)).frame(height: 1)
            }
            HStack {
                Text("Unit").font(.system(.title3))
                Spacer()
                Menu {
                    ForEach(HabitUnit.allCases) { unit in
                        Button(unit.rawValue.capitalized) {
                            draft.goalUnit = unit.rawValue
                            useCustomUnit = false
                        }
                    }
                    Divider()
                    Button("Custom…") {
                        useCustomUnit = true
                        customUnitText = "" // start empty to show placeholder
                        draft.goalUnit = "" // clear previous unit display
                        // focus after short delay to allow menu dismissal
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { customUnitFocused = true }
                    }
                } label: {
                    HStack(spacing: 4) {
                        let display = useCustomUnit ? (customUnitText.isEmpty ? "Custom" : customUnitText) : (draft.goalUnit ?? HabitUnit.cups.rawValue)
                        Text(display).foregroundStyle(.gray)
                        Image(systemName: "chevron.up.chevron.down").foregroundStyle(.gray)
                    }
                }
            }
            .padding(.vertical, 16)

            if useCustomUnit {
                VStack(alignment: .center, spacing: 0) {
                    TextField("Custom", text: $customUnitText)
                        .textFieldStyle(.plain) // no bezel/background
                        .textInputAutocapitalization(.sentences)
                        .autocorrectionDisabled(false)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 0) // no horizontal padding for this TextField
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .focused($customUnitFocused)
                        .onChange(of: customUnitText) { _, newValue in
                            draft.goalUnit = newValue.trimmingCharacters(in: .whitespaces)
                        }
                        .onSubmit { customUnitFocused = false }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Color.clear.glassTint())
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .animation(.spring(response: 0.35, dampingFraction: 0.9), value: useCustomUnit)
    }
}
