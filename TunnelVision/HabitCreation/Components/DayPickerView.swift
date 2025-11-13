import SwiftUI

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
        .background(Color.clear.glassTint())
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func toggle(_ day: Int) { if selectedDays.contains(day) { selectedDays.remove(day) } else { selectedDays.insert(day) } }
}


