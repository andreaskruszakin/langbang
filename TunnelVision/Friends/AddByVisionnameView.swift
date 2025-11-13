import SwiftUI

struct AddByVisionnameView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var supabase = SupabaseManager.shared

    @State private var input: String = ""
    @State private var isSubmitting: Bool = false
    @State private var message: String? = nil

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                Text("Add by Visionname or Referral Code")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)

                TextField("Enter Visionname or Referral Code", text: $input)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.06))
                    )
                    .submitLabel(.send)
                    .onSubmit { send() }

                if let username = supabase.userProfile?.username, !username.isEmpty {
                    Text("By the way, your Visionname is \(username)")
                        .font(.body)
                        .foregroundStyle(.gray)
                }

                Button(action: send) {
                    Text("Send request")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.white.opacity(canSend ? 1 : 0.5))
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
                .disabled(!canSend || isSubmitting)

                if let message = message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.gray)
                }

                Spacer()
            }
            .padding(16)
        }
        .navigationBarBackButtonHidden(false)
    }

    private var canSend: Bool { !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func send() {
        let query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, !isSubmitting else { return }
        isSubmitting = true
        message = nil

        // TODO: When referral codes are implemented, detect and resolve referral → user id

        // 1) Direct UUID path
        if let uid = UUID(uuidString: query) {
            supabase.sendFriendRequest(to: uid.uuidString) { success, error in
                DispatchQueue.main.async {
                    self.isSubmitting = false
                    if success { self.message = "Request sent"; self.input = "" } else { self.message = error ?? "Failed to send request" }
                }
            }
            return
        }

        // 2) Username lookup
        supabase.searchUsers(query: query) { results, error in
            DispatchQueue.main.async {
                if let users = results {
                    if let exact = users.first(where: { $0.username.lowercased() == query.lowercased() }) ?? users.first {
                        self.supabase.sendFriendRequest(to: exact.id) { success, error in
                            DispatchQueue.main.async {
                                self.isSubmitting = false
                                if success { self.message = "Request sent to @\(exact.username)"; self.input = "" } else { self.message = error ?? "Failed to send request" }
                            }
                        }
                    } else {
                        self.isSubmitting = false
                        self.message = "User not found"
                    }
                } else {
                    self.isSubmitting = false
                    self.message = error ?? "Search failed"
                }
            }
        }
    }
}

#Preview {
    NavigationStack { AddByVisionnameView() }
        .preferredColorScheme(.dark)
}


