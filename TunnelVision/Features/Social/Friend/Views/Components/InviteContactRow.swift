import SwiftUI

struct InviteContactRow: View {
    let contact: ContactItem
    let shareURL: URL = URL(string: "https://tunnelvision.app")!

    var body: some View {
        UserRow(
            displayName: contact.name,
            username: "In your contacts",
            accessory: AnyView(inviteButton),
            customLeading: AnyView(avatar)
        )
    }
    
    @ViewBuilder
    private var inviteButton: some View {
        Group {
             if #available(iOS 26.0, *) {
                ShareLink(item: shareURL) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.footnote.weight(.bold))
                        Text("Invite")
                            .font(.footnote.weight(.semibold))
                    }
                }
                 .tint(.white)
                .buttonStyle(.glass)
            } else {
                ShareLink(item: shareURL) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Invite")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(width: 64, height: 28)
                    .background(.ultraThinMaterial, in: Capsule())
                }
            }
        }
    }

    private var initials: String {
        let trimmed = contact.initials.trimmed
        return trimmed.isEmpty ? String(contact.name.prefix(2)).uppercased() : trimmed.uppercased()
    }
    private var avatar: some View {
        ZStack {
            Circle().fill(Color.white.opacity(0.08))
            Text(initials)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: 30, height: 30)
        .overlay {
            ZStack {
                Circle().stroke(.white, lineWidth: 2)
                Circle().stroke(Color(red: 0.1098, green: 0.1098, blue: 0.1192).opacity(1), lineWidth: 0.5)
            }
        }
    }
}

#Preview {
    ZStack { AppBackground()
        InviteContactRow(contact: .init(id: "1", name: "Jane Doe", initials: "JD"))
            .padding()
    }
    .preferredColorScheme(.dark)
}
