import SwiftUI

struct AddByVisionnameView: View {
    let factory: PresentationDependencyFactory
    @Environment(\.dismiss) private var dismiss
    @Environment(AuthStore.self) private var authStore

    @State private var input: String = ""
    @State private var isSubmitting: Bool = false
    @State private var message: String? = nil
    @State private var showNoUserOverlay: Bool = false

    init(factory: PresentationDependencyFactory) {
        self.factory = factory
    }

    var body: some View {
        ZStack {
            Color(red: 0.1098, green: 0.1098, blue: 0.1192).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                StyledTextField(
                    placeholder: "Enter Visionname or Referral Code",
                    text: $input
                )
                .submitLabel(.send)
                .onSubmit { send() }
                .onChange(of: input) { _, _ in
                    // hide overlay while typing again
                    withAnimation(.easeOut(duration: 0.2)) {
                        showNoUserOverlay = false
                    }
                }

                if let username = authStore.userProfile?.username, !username.isEmpty {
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
            ActionButton(
                title: "Send request",
                style: .primary,
                isLoading: isSubmitting,
                isDisabled: !canSend
            ) {
                send()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .navigationBarBackButtonHidden(false)
        .toolbarTitleDisplayMode(.inline)
        .navigationTitle("Visionname or Referral Code")
    }

    private var canSend: Bool { !input.trimmed.isEmpty }

    private func send() {
        let query = input.trimmed
        guard !query.isEmpty, !isSubmitting else { return }
        isSubmitting = true
        message = nil

        // TODO: When referral codes are implemented, detect and resolve referral → user id

        // 1) Direct UUID path
        if let uid = UUID(uuidString: query) {
            Task {
                do {
                    try await factory.friendsService.sendFriendRequest(to: uid)
                    isSubmitting = false
                    message = "Request sent"
                    input = ""
                } catch {
                    isSubmitting = false
                    message = error.localizedDescription
                }
            }
            return
        }

        // 2) Username lookup
        Task {
            do {
                let users = try await factory.friendsService.searchUsers(query: query)
                if let exact = users.first(where: { $0.username.lowercased() == query.lowercased() }) ?? users.first, !users.isEmpty {
                    guard let userId = UUID(uuidString: exact.id) else {
                        isSubmitting = false
                        message = "Invalid user id"
                        return
                    }
                    try await factory.friendsService.sendFriendRequest(to: userId)
                    isSubmitting = false
                    message = "Request sent to @\(exact.username)"
                    input = ""
                } else {
                    isSubmitting = false
                    message = "User not found"
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                        showNoUserOverlay = true
                    }
                }
            } catch {
                isSubmitting = false
                message = error.localizedDescription
                withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                    showNoUserOverlay = true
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
    let factory = MockAppContainer()
    NavigationStack { AddByVisionnameView(factory: factory) }
        .preferredColorScheme(.dark)
        .withAppContainer(factory)
}
