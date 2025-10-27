import SwiftUI

struct HabitSelectionView: View {
    var onSelect: (HabitType) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            ScrollView { content }
                .scrollDisabled(true)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("HABITS")
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(.gray)
            VStack(alignment: .leading, spacing: 8) {
                row(system: "play.fill", title: "Timer Habit", subtitle: "e.g. Focus Session 25 minutes") { select(.timer) }
                row(system: "calendar.badge.clock", title: "Schedule Habit", subtitle: "e.g. Workout 7 AM to 8 AM") { select(.schedule) }
                row(system: "chart.bar.fill", title: "Tracking Habit", subtitle: "Drink 8 cups of water daily") { select(.track) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 32.0)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func row(system: String, title: String, subtitle: String, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 8) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: system)
                        .font(.system(size: 20))
                        .frame(width: 42, height: 42)
                        .background(Color(red: 0.22745, green: 0.22745, blue: 0.23605))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(.headline, weight: .medium))
                            .foregroundStyle(.white)
                        Text(subtitle)
                            .font(.system(.footnote, weight: .medium))
                            .foregroundStyle(.gray)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 18))
                    .foregroundStyle(.gray)
                    .frame(width: 18, height: 18)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .circular)
                    .stroke(.quaternary)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .circular))
        }
        .buttonStyle(.plain)
    }

    private func select(_ type: HabitType) {
        onSelect(type)
        dismiss()
    }
}

#Preview {
    HabitSelectionView { _ in }
        .preferredColorScheme(.dark)
}


