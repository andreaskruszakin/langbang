import SwiftUI

struct TrackEditorView: View {
    let onSelectAll: () -> Void
    @Binding var draft: HabitDraft
    var onHealthSyncToggle: ((Bool) async -> Void)? = nil
    @State private var useCustomUnit: Bool = false
    @State private var customUnitText: String = ""
    @State private var didInitializeToggleState: Bool = false
    @SwiftUI.FocusState private var customUnitFocused: Bool
    @SwiftUI.FocusState private var amountFocused: Bool

    private var isHealthBackedTarget: Bool {
        draft.healthSync != nil
    }

    private var healthMetric: HabitHealthMetric? {
        draft.healthSync?.metric
    }

    private var healthMetricLabel: String {
        healthMetric?.displayName ?? "Health Data"
    }

    private var healthUnitOptions: [String] {
        healthMetric?.supportedGoalUnits ?? []
    }

    private var showsHealthUnitPicker: Bool {
        isHealthBackedTarget && healthUnitOptions.count > 1
    }

    private var isCustomUnit: Bool {
        guard !isHealthBackedTarget else { return false }
        guard let unit = draft.goalUnit, !unit.isEmpty else { return false }
        return HabitUnit(rawValue: unit) == nil
    }

    private var shouldShowTargetDetails: Bool {
        draft.goalEnabled
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Daily Target")
                    if isHealthBackedTarget {
                        HStack(spacing: 6) {
                            appleHealthBadgeIcon
                            Text("Synced from Apple Health • \(healthMetricLabel)")
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .minimumScaleFactor(0.92)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .font(.footnote)
                        .foregroundStyle(.gray)
                    }
                }
                Spacer()
                Toggle("", isOn: $draft.goalEnabled.animation(.easeInOut(duration: 0.25)))
                    .labelsHidden()
                    .tint(.green)
            }
            .font(.system(.title3))
            .foregroundStyle(.primary)
            .padding(.vertical, 16)

            if shouldShowTargetDetails {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.white.opacity(0.2))
                        .frame(height: 1)

                    targetDetails
                }
                .transition(
                    .asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .top)),
                        removal: .opacity.combined(with: .move(edge: .bottom))
                    )
                )
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Color.clear.glassTint())
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onAppear {
            if isHealthBackedTarget {
                draft.goalEnabled = draft.healthSync?.isEnabled == true
                ensureHealthDefaults()
                return
            }

            if isCustomUnit {
                useCustomUnit = true
                customUnitText = draft.goalUnit ?? ""
            }
            didInitializeToggleState = true
        }
        .onChange(of: draft.goalEnabled) { _, enabled in
            guard didInitializeToggleState else { return }

            if isHealthBackedTarget {
                draft.healthSync?.isEnabled = enabled
                if enabled {
                    ensureHealthDefaults()
                }
                Task {
                    await onHealthSyncToggle?(enabled)
                }
                return
            }

            if enabled {
                if (draft.goalValue ?? 0) <= 0 {
                    draft.goalValue = 1
                }
                if (draft.goalUnit ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    draft.goalUnit = HabitUnit.times.rawValue
                }
            }
        }
        .onChange(of: draft.healthSync?.metric) { _, _ in
            guard isHealthBackedTarget else { return }
            ensureHealthDefaults()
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
        onSelectAll()
    }

    private var selectedHealthUnitDisplay: String {
        guard let metric = healthMetric else { return "Unit" }
        let normalized = metric.normalizedGoalUnit(draft.goalUnit)
        return healthUnitDisplayName(normalized)
    }

    private func healthUnitDisplayName(_ unit: String) -> String {
        switch unit {
        case "steps":
            return "Steps"
        case "m":
            return "Meters"
        case "km":
            return "Kilometers"
        case "mi":
            return "Miles"
        case "floors":
            return "Floors"
        case "kcal":
            return "kcal"
        case "min":
            return "Minutes"
        case "h":
            return "Hours"
        case "ml":
            return "ml"
        case "l":
            return "Liters"
        default:
            return unit
        }
    }

    private func ensureHealthDefaults() {
        guard let metric = healthMetric else { return }
        useCustomUnit = false
        customUnitText = ""

        let normalizedUnit = metric.normalizedGoalUnit(draft.goalUnit)
        if draft.goalUnit != normalizedUnit {
            draft.goalUnit = normalizedUnit
        }

        if (draft.goalValue ?? 0) <= 0 {
            draft.goalValue = metric.defaultGoalValue(for: draft.goalUnit)
        }
    }

    private var appleHealthBadgeIcon: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(.white)
            .frame(width: 12, height: 12)
            .overlay(alignment: .topTrailing) {
                Image(systemName: "heart.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 5.5, height: 5)
                    .foregroundStyle(Color(red: 1.0, green: 0.31, blue: 0.53))
                    .padding(.top, 2)
                    .padding(.trailing, 2)
            }
    }

    private var targetDetails: some View {
        VStack(spacing: 0) {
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
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(0.1))
                        selectAllText()
                    }
                }
                .onChange(of: amountFocused) { _, focused in
                    if focused {
                        Task { @MainActor in
                            try? await Task.sleep(for: .seconds(0.1))
                            selectAllText()
                        }
                    }
                }
            }
            .padding(.vertical, 16)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.white.opacity(0.2)).frame(height: 1)
            }

            if isHealthBackedTarget {
                HStack {
                    Text("Unit").font(.system(.title3))
                    Spacer()
                    if showsHealthUnitPicker {
                        Menu {
                            ForEach(healthUnitOptions, id: \.self) { unit in
                                Button(healthUnitDisplayName(unit)) {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        draft.goalUnit = healthMetric?.normalizedGoalUnit(unit)
                                        if let metric = healthMetric, (draft.goalValue ?? 0) <= 0 {
                                            draft.goalValue = metric.defaultGoalValue(for: draft.goalUnit)
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(selectedHealthUnitDisplay)
                                    .foregroundStyle(.gray)
                                Image(systemName: "chevron.up.chevron.down")
                                    .foregroundStyle(.gray)
                            }
                        }
                    } else {
                        Text(selectedHealthUnitDisplay)
                            .foregroundStyle(.gray)
                    }
                }
                .padding(.vertical, 16)
            } else {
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
                            Task { @MainActor in
                                try? await Task.sleep(for: .seconds(0.25))
                                customUnitFocused = true
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            let display = useCustomUnit
                                ? (customUnitText.isEmpty ? "Custom" : customUnitText)
                                : (draft.goalUnit ?? HabitUnit.times.rawValue)
                            Text(display).foregroundStyle(.gray)
                            Image(systemName: "chevron.up.chevron.down").foregroundStyle(.gray)
                        }
                    }
                }
                .padding(.vertical, 16)

                if useCustomUnit {
                    customUnitField
                }
            }
        }
    }
}
