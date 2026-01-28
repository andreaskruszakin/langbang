import SwiftUI

struct TrackEditorView: View {
    @Environment(\.appDependencies) private var dependencies
    @Binding var draft: HabitDraft
    @State private var showUnitMenu: Bool = false
    @State private var useCustomUnit: Bool = false
    @State private var customUnitText: String = ""
    @SwiftUI.FocusState private var customUnitFocused: Bool
    @SwiftUI.FocusState private var amountFocused: Bool
    
    /// Check if the current goalUnit is a custom (non-enum) value
    private var isCustomUnit: Bool {
        guard let unit = draft.goalUnit, !unit.isEmpty else { return false }
        return HabitUnit(rawValue: unit) == nil
    }

    var body: some View {
        VStack(spacing: 0) {
            // Target toggle row
            HStack {
                Text("Daily Target")
                Spacer()
                Toggle("", isOn: $draft.goalEnabled.animation(.easeInOut(duration: 0.25)))
                    .labelsHidden()
                    .tint(.green)
            }
            .font(.system(.title3))
            .foregroundStyle(.primary)
            .padding(.vertical, 16)

            // Amount and Unit rows - animate in/out based on goalEnabled
            if draft.goalEnabled {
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
                    .focused($amountFocused)
                    .onTapGesture {
                        // Delay to allow focus to happen first, then select all
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            selectAllText()
                        }
                    }
                    .onChange(of: amountFocused) { _, focused in
                        if focused {
                            // Select all when focused
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                selectAllText()
                            }
                        }
                    }
                }
                .padding(.vertical, 16)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.white.opacity(0.2)).frame(height: 1)
                }

                HStack {
                    Text("Unit").font(.system(.title3))
                    Spacer()
                    Menu {
                        ForEach(HabitUnit.allCases) { unit in
                            Button(unit.rawValue.capitalized) {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    draft.goalUnit = unit.rawValue
                                    useCustomUnit = false
                                }
                            }
                        }
                        Divider()
                        Button("Custom…") {
                            withAnimation(.easeOut(duration: 0.2)) {
                                useCustomUnit = true
                                customUnitText = ""
                                draft.goalUnit = ""
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                customUnitFocused = true
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            let display = useCustomUnit ? (customUnitText.isEmpty ? "Custom" : customUnitText) : (draft.goalUnit ?? HabitUnit.times.rawValue)
                            Text(display).foregroundStyle(.gray)
                            Image(systemName: "chevron.up.chevron.down").foregroundStyle(.gray)
                        }
                    }
                }
                .padding(.vertical, 16)

                // Custom unit text field
                if useCustomUnit {
                    customUnitField
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Color.clear.glassTint())
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onAppear {
            // Initialize custom unit state from draft if needed
            if isCustomUnit {
                useCustomUnit = true
                customUnitText = draft.goalUnit ?? ""
            }
        }
    }

    private var customUnitField: some View {
        TextField("Enter custom unit", text: $customUnitText)
            .textFieldStyle(.plain)
            .textInputAutocapitalization(.sentences)
            .autocorrectionDisabled(false)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .focused($customUnitFocused)
            .onChange(of: customUnitText) { _, newValue in
                draft.goalUnit = newValue.trimmingCharacters(in: .whitespaces)
            }
            .onSubmit { customUnitFocused = false }
            .transition(.opacity.animation(.easeInOut(duration: 0.15)))
    }
    
    /// Selects all text in the currently focused text field.
    private func selectAllText() {
        dependencies.keyboardDismisser.selectAll()
    }
}
