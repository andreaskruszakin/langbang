import SwiftUI

struct InviteContactRow: View {
    let contact: ContactItem
    let shareURL: URL = URL(string: "https://tunnelvision.app")!

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.white.opacity(0.08))
                Text(initials)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(contact.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                Text("In your contacts")
                    .font(.system(size: 12))
                    .foregroundStyle(.gray)
            }
            Spacer()
            ShareLink(item: shareURL) {
                Text("Invite")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 64, height: 28)
                    .background(
                        Group {
                            if #available(iOS 26.0, *) {
                                Color.clear.glassEffect(.regular.tint(.white).interactive(), in: Capsule())
                            } else {
                                Color.clear.background(.ultraThinMaterial, in: Capsule())
                            }
                        }
                    )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var initials: String {
        let trimmed = contact.initials.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(contact.name.prefix(2)).uppercased() : trimmed.uppercased()
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea()
        InviteContactRow(contact: .init(id: "1", name: "Jane Doe", initials: "JD"))
            .padding()
    }
    .preferredColorScheme(.dark)
}


