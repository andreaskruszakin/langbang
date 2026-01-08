import SwiftUI

struct VisionTimePickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var pickSpecific: Bool
    @Binding var date: Date

    @State private var contentHeight: CGFloat = 480

    private let cardDark = Color(red: 0.1098, green: 0.1098, blue: 0.11452)
    private let cardLight = Color(red: 0.9608, green: 0.9608, blue: 0.9686) // #F5F5F7

    init(pickSpecific: Binding<Bool>, date: Binding<Date>) {
        self._pickSpecific = pickSpecific
        self._date = date
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12.0) {
                // Spacing from grabber
                Spacer().frame(height: 12)

                Text("Select your Time")
                    .font(.system(.body, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .center)

                VStack(alignment: .leading, spacing: 12.0) {
                    // Not sure yet
                    card(selected: !pickSpecific) {
                        HStack(spacing: 24.0) {
                            Image(systemName: "clock.badge.questionmark.fill")
                                .font(.system(size: 20.0, weight: .semibold))
                                .frame(width: 24.0, height: 24.0)
                                .foregroundStyle(pickSpecific ? .white : .black)
                            VStack(alignment: .leading, spacing: 4.0) {
                                Text("Not sure yet")
                                    .font(.system(.headline, weight: .semibold))
                                    .foregroundStyle(pickSpecific ? .white : .black)
                                Text("Reminder shows up based on usual activity.")
                                    .font(.system(.subheadline))
                                    .foregroundStyle(pickSpecific ? Color(red: 0.6, green: 0.6, blue: 0.60944) : .gray)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .onTapGesture {
                        pickSpecific = false
                        dismiss()
                    }

                    // Specific time
                    card(selected: pickSpecific) {
                        VStack(alignment: .leading, spacing: 8.0) {
                            HStack(spacing: 24.0) {
                                Image(systemName: "clock.fill")
                                    .font(.system(size: 20.0, weight: .semibold))
                                    .frame(width: 24.0, height: 24.0)
                                    .foregroundStyle(pickSpecific ? .black : .white)
                                VStack(alignment: .leading, spacing: 4.0) {
                                    Text(formatted(date))
                                        .font(.system(.headline, weight: .semibold))
                                        .foregroundStyle(pickSpecific ? .black : .white)
                                    Text("Reminder shows up around this time.")
                                        .font(.system(.subheadline))
                                        .foregroundStyle(pickSpecific ? .gray : Color(red: 0.6, green: 0.6, blue: 0.60944))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            DatePicker("", selection: $date, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.wheel)
                                .colorMultiply(pickSpecific ? .black : .white)
                        }
                    }
                    .onTapGesture { pickSpecific = true }
                }
                .padding(.horizontal, 8)

                Spacer().frame(height: 8)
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

    private func card<Content: View>(selected: Bool, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0.0) {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipped()
                .padding(.vertical, 16)
                .padding(.leading, 24)
                .padding(.trailing, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? cardLight : cardDark)
        .clipShape(RoundedRectangle(cornerRadius: 16.0, style: .circular))
    }

    private func formatted(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    private func clamp(_ h: CGFloat) -> CGFloat { max(420, min(560, h)) }
}

#Preview {
    VisionTimePickerSheet(pickSpecific: .constant(true), date: .constant(Date()))
}
