import SwiftUI

struct GoalPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var value: Int
    @Binding var unit: String

    @State private var contentHeight: CGFloat = 320
    private let minValue = 1
    private let maxValue = 999

    init(value: Binding<Int>, unit: Binding<String>) {
        self._value = value
        self._unit = unit
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12.0) {
                // Spacing from grabber
                Spacer().frame(height: 12)

                Text("Select your Goal")
                    .font(.system(.body, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .center)

                // Label + unit row
                HStack(spacing: 8.0) {
                    HStack(spacing: 0.0) {
                        Text("Label")
                            .font(.system(.headline))
                            .foregroundStyle(.white)
                        Spacer()
                        TextField("", text: $unit, prompt: Text("Rep").foregroundStyle(Color(.systemGray3)))
                            .textFieldStyle(.plain)
                            .foregroundColor(.white)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .background(Color(red: 0.1098, green: 0.1098, blue: 0.11452))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .padding(.horizontal, 24)

                // Goal section
                VStack(alignment: .leading, spacing: 24.0) {
                    HStack(spacing: 24.0) {
                        Image(systemName: "dot.scope")
                            .font(.system(size: 20.0, weight: .semibold))
                            .frame(width: 24.0, height: 24.0)
                            .foregroundColor(.white)
                        VStack(alignment: .leading, spacing: 4.0) {
                            Text("Goal")
                                .font(.system(.headline, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("Pick your target: sets, minutes, pages…")
                                .font(.system(.subheadline))
                                .foregroundStyle(Color(red: 0.6, green: 0.6, blue: 0.60944))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .clipped()

                    HStack(spacing: 8.0) {
                        Button(action: decrement) {
                            Image(systemName: "minus")
                                .font(.system(size: 24.0, weight: .semibold))
                                .frame(width: 24.0, height: 24.0)
                                .foregroundColor(.white)
                        }
                        .frame(width: 40.0, height: 40.0)
                        .background(Color(red: 0.22739, green: 0.22778, blue: 0.23795))
                        .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))

                        Spacer()

                        Text("\(value)")
                            .font(.system(size: 50, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)

                        Spacer()

                        Button(action: increment) {
                            Image(systemName: "plus")
                                .font(.system(size: 24.0, weight: .semibold))
                                .frame(width: 24.0, height: 24.0)
                                .foregroundColor(.white)
                        }
                        .frame(width: 40.0, height: 40.0)
                        .background(Color(red: 0.22739, green: 0.22778, blue: 0.23795))
                        .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.trailing, 12.0)
                .padding([.bottom, .leading], 24.0)
                .padding(.top, 8.0)
                .frame(maxWidth: .infinity, alignment: .leading)

                Spacer().frame(height: 16)
            }
            .background(
                GeometryReader { gp in
                    Color.clear
                        .onAppear { contentHeight = clamp(gp.size.height) }
                        .onChange(of: gp.size.height) { _, newValue in
                            contentHeight = clamp(newValue)
                        }
                }
            )
        }
        .presentationDragIndicator(.visible)
        .presentationDetents([.height(contentHeight)])
        .preferredColorScheme(.dark)
    }

    private func clamp(_ h: CGFloat) -> CGFloat { max(280, min(420, h)) }

    private func decrement() { value = max(minValue, value - 1) }
    private func increment() { value = min(maxValue, value + 1) }
}

#Preview {
    GoalPickerSheet(value: .constant(1), unit: .constant("Rep"))
}
