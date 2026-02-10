import SwiftUI

struct ProfileInsightsSummaryView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Summary")
                .font(.system(.footnote, weight: .semibold))
                .foregroundStyle(.white.opacity(0.45))

            Text(text)
                .font(.system(.title2, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ProfileTopHabitsCard: View {
    let items: [ProfileTopHabitDisplay]
    let footerText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Top Habits")
                .font(.system(.footnote, weight: .semibold))
                .foregroundStyle(.white.opacity(0.45))

            if items.isEmpty {
                Text("Complete a few habits to see your top habits.")
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.white.opacity(0.55))
            } else {
                VStack(spacing: 0) {
                    ForEach(items.indices, id: \.self) { index in
                        ProfileTopHabitRow(item: items[index])

                        if index < items.count - 1 {
                            Divider()
                                .background(Color.white.opacity(0.08))
                                .padding(.leading, 56)
                        }
                    }
                }
            }

            if let footerText, !footerText.isEmpty {
                Text(footerText)
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(white: 0.10),
                            Color(white: 0.07)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }
}

struct ProfileTopHabitRow: View {
    let item: ProfileTopHabitDisplay

    var body: some View {
        HStack(spacing: 12) {
            Text(item.emoji)
                .font(.system(size: 22, weight: .semibold))
                .frame(width: 40, height: 40, alignment: .center)

            Text(item.title)
                .font(.system(.body, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

            Text(item.rateText)
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.leading, 8)

            Image(systemName: item.isUp ? "arrow.up" : "arrow.down")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.white))
        }
        .padding(.vertical, 10)
    }
}
