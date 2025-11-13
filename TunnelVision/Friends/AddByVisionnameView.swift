import SwiftUI

struct AddByVisionnameView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var supabase = SupabaseManager.shared

    @State private var input: String = ""
    @State private var isSubmitting: Bool = false
    @State private var message: String? = nil
    @State private var showNoUserOverlay: Bool = false

    var body: some View {
        ZStack {
            Color(red: 0.1098, green: 0.1098, blue: 0.1192).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                TextField("Enter Visionname or Referral Code", text: $input)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.06))
                            .stroke(Color.white.opacity(0.12), lineWidth: 1.0)
                    )
                    .submitLabel(.send)
                    .onSubmit { send() }
                    .onChange(of: input) { _, _ in
                        // hide overlay while typing again
                        withAnimation(.easeOut(duration: 0.2)) {
                            showNoUserOverlay = false
                        }
                    }

                if let username = supabase.userProfile?.username, !username.isEmpty {
                    (
                        Text("By the way, your Vision Name is ")
                            .foregroundStyle(.gray)
                        + Text(username)
                            .foregroundStyle(.white)
                            .fontWeight(.semibold)
                    )
                    .font(.footnote)
                }

                if let message = message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.gray)
                }

                Spacer()
            }
            .padding(16)
        }
        .overlay(alignment: .center) {
            if showNoUserOverlay {
                noUserFoundOverlay
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .safeAreaInset(edge: .bottom) {
            Group {
                if #available(iOS 26.0, *) {
                    Button(action: send) {
                        Text("Send request")
                            .font(.system(size: 17, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundStyle(canSend ? .black : Color.white.opacity(0.5))
                    }
                    .buttonStyle(.glassProminent)
                    .tint(canSend ? .white : Color.white.opacity(0.2))
                    .disabled(!canSend || isSubmitting)
                } else {
                    Button(action: send) {
                        Text("Send request")
                            .font(.system(size: 17, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .foregroundStyle(canSend ? .black : Color.white.opacity(0.5))
                            .background(canSend ? Color.white : Color.white.opacity(0.06), in: Capsule())
                    }
                    .disabled(!canSend || isSubmitting)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .background {
                // Optional: provide a subtle material behind the button when floating
                Color.clear
            }
        }
        .navigationBarBackButtonHidden(false)
        .toolbarTitleDisplayMode(.inline)
        .navigationTitle("Visionname or Referral Code")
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
                    if let exact = users.first(where: { $0.username.lowercased() == query.lowercased() }) ?? users.first, !users.isEmpty {
                        self.supabase.sendFriendRequest(to: exact.id) { success, error in
                            DispatchQueue.main.async {
                                self.isSubmitting = false
                                if success { self.message = "Request sent to @\(exact.username)"; self.input = "" } else { self.message = error ?? "Failed to send request" }
                            }
                        }
                    } else {
                        self.isSubmitting = false
                        self.message = "User not found"
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                            self.showNoUserOverlay = true
                        }
                    }
                } else {
                    self.isSubmitting = false
                    self.message = error ?? "Search failed"
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                        self.showNoUserOverlay = true
                    }
                }
            }
        }
    }

    // MARK: - Views
    private var noUserFoundOverlay: some View {
        InlineStatusOverlay(
            icon: "person.crop.circle.fill.badge.xmark",
            message: "No user found to add",
            tint: Color(red: 1, green: 0.25, blue: 0.45),
            gradient: [
                Color(red: 0.35, green: 0, blue: 0.05).opacity(0.9),
                Color(red: 0.15, green: 0, blue: 0.05).opacity(0.9)
            ]
        )
        .padding(.top, 24)
    }
}

#Preview {
    NavigationStack { AddByVisionnameView() }
        .preferredColorScheme(.dark)
}
