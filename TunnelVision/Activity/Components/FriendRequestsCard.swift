import SwiftUI

struct FriendRequestsCard: View {
    let pendingCount: Int
    let firstRequester: String?
    let latestDate: Date?
    let onTap: () -> Void

    private var subtitle: String {
        if pendingCount == 0 { return "You don't have any pending requests" }
        let who: String
        if let first = firstRequester, pendingCount > 1 {
            who = "\(first) and \(pendingCount - 1) others send you a friend request"
        } else if let first = firstRequester {
            who = "\(first) sent you a friend request"
        } else {
            who = pendingCount == 1 ? "1 request" : "\(pendingCount) requests"
        }
        return who
    }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 8) {
                ZStack {
                    Image(systemName: "person.2.fill").foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Friends requests").font(.footnote.weight(.bold)).foregroundStyle(.primary)
                    Text(subtitle).font(.footnote).foregroundStyle(.gray).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.gray)
                    .frame(width: 10, height: 14)
            }
            .padding(16)
            .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192, opacity: 0.8), in: RoundedRectangle(cornerRadius: 16, style: .circular))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(spacing: 16) {
        FriendRequestsCard(pendingCount: 0, firstRequester: nil, latestDate: nil) {}
        FriendRequestsCard(pendingCount: 3, firstRequester: "pukhadavid", latestDate: Date()) {}
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
