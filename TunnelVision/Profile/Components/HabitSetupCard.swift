import SwiftUI

/// Compact setup card shown in the Setup section: emoji/icon, title, subtitle, and optionally a trailing "+ Add" glass button
struct HabitSetupCard: View {
    let emoji: String
    let title: String
    let subtitle: String
    var onAdd: (() -> Void)? = nil
    var showAddButton: Bool {
        onAdd != nil
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                Text(emoji)
                    .font(.largeTitle)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)

                    Text(subtitle)
                        .font(.footnote)
                        .fontWeight(.medium)
                        .foregroundStyle(.gray)
                }
            }

            Spacer(minLength: 12)

            if showAddButton, let onAdd = onAdd {
                if #available(iOS 26.0, *) {
                    Button(action: onAdd) {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                            Text("Add")
                        }
                        .font(.footnote)
                        .fontWeight(.semibold)
                    }
                    .buttonStyle(.glass)
                } else {
                    Button(action: onAdd) {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                            Text("Add")
                        }
                        .font(.footnote)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay { Capsule().stroke(Color.white.opacity(0.18)) }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .circular)
                .fill(Color.white.opacity(0.03))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .circular)
                .stroke(.quaternary, lineWidth: 1)
        }
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea()
        VStack(spacing: 16) {
            HabitSetupCard(emoji: "💻", title: "Work Time", subtitle: "Weekdays, 09:00 – 17:00") {}
            HabitSetupCard(emoji: "💧", title: "Drink water", subtitle: "Everyday, 8 times") {}
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
