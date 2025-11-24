import SwiftUI

struct DayPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let dayLetters: [String] = ["M", "T", "W", "T", "F", "S", "S"]

    @Binding var selected: Set<Int>
    @State private var contentHeight: CGFloat = 280 // initial fallback
    private let dayBoxDefault = Color(red: 0.3536, green: 0.35394, blue: 0.36296)

    init(selected: Binding<Set<Int>>) {
        self._selected = selected
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12.0) {
                // Spacing from the grabber
                Spacer().frame(height: 12)

                Text("Select your Days")
                    .font(.system(.body, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .center)

                VStack(alignment: .leading, spacing: 24.0) {
                    HStack(spacing: 24.0) {
                        Image(systemName: "repeat")
                            .font(.system(size: 20.0, weight: .semibold))
                            .frame(width: 24.0, height: 24.0)
                            .foregroundColor(.white)
                        VStack(alignment: .leading, spacing: 4.0) {
                            Text("Repeat")
                                .font(.system(.headline, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("Pick the days you want to show up.")
                                .font(.system(.subheadline))
                                .foregroundStyle(Color(red: 0.6, green: 0.6, blue: 0.60944))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .clipped()

                    HStack(alignment: .top, spacing: 8.0) {
                        ForEach(0..<7, id: \.self) { index in
                            VStack(spacing: 16.0) {
                                Text(dayLetters[index])
                                    .font(.system(.callout, weight: .semibold))
                                    .foregroundColor(selected.contains(index + 1) ? .white : Color(.quaternaryLabel))
                                RoundedRectangle(cornerRadius: 4.0, style: .circular)
                                    .fill(selected.contains(index + 1) ? Color.white : dayBoxDefault)
                                    .frame(width: 41.0, height: 31.0, alignment: .center)
                                    .onTapGesture { toggle(index + 1) }
                            }
                        }
                    }
                }
                .padding(.trailing, 12.0)
                .padding(.leading, 24.0)
                .padding(.vertical, 16.0)
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipShape(RoundedRectangle(cornerRadius: 16.0, style: .circular))

                // Bottom padding so content isn't tight against edges
                Spacer().frame(height: 16)
            }
            .padding(.horizontal, 8.0)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(
                GeometryReader { gp in
                    Color.clear
                        .onAppear { contentHeight = max(240, gp.size.height) }
                        .onChange(of: gp.size.height) { _, newValue in
                            contentHeight = max(240, newValue)
                        }
                }
            )
        }
        .presentationDragIndicator(.visible)
        .presentationDetents([.height(contentHeight)])
        .preferredColorScheme(.dark)
    }

    private func toggle(_ day: Int) {
        if selected.contains(day) {
            selected.remove(day)
        } else {
            selected.insert(day)
        }
    }
}

#Preview {
    DayPickerSheet(selected: .constant(Set([1,2,3,4,5])))
}
