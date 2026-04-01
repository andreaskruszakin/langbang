import SwiftUI

struct HabitReflectionDetailView: View {
    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss

    // MARK: - State

    @State private var vm: HabitReflectionDetailViewModel
    @State private var showDeleteConfirmation = false
    private let onDeleted: (() -> Void)?

    // MARK: - Init

    init(
        viewModel: HabitReflectionDetailViewModel,
        onDeleted: (() -> Void)? = nil
    ) {
        _vm = State(initialValue: viewModel)
        self.onDeleted = onDeleted
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    headerSection
                    messagesSection
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("Reflection")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                        .font(.headline.weight(.semibold))
                }
                .tint(DSColors.textPrimary)
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    showDeleteConfirmation = true
                } label: {
                    if vm.isDeleting {
                        ProgressView()
                            .tint(DSColors.error)
                    } else {
                        Image(systemName: "trash")
                            .font(.headline.weight(.semibold))
                    }
                }
                .disabled(vm.isDeleting || vm.isLoading)
                .tint(DSColors.error)
                .accessibilityLabel("Delete reflection")
            }
        }
        .alert("Delete reflection?", isPresented: $showDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                Task {
                    let didDelete = await vm.deleteCurrentReflection()
                    guard didDelete else { return }
                    onDeleted?()
                    dismiss()
                }
            }
        } message: {
            Text("This reflection will be permanently removed.")
        }
        .task {
            await vm.onAppear()
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(vm.timestampText)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.white.opacity(0.35))
                .tracking(1.8)
                .textCase(.uppercase)

            HStack(spacing: 6) {
                if !vm.habitEmoji.isEmpty {
                    Text(vm.habitEmoji)
                        .font(.subheadline)
                }
                Text(vm.habitName.isEmpty ? "GOAL" : vm.habitName)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(DSColors.textTertiary)
                    .textCase(.uppercase)
            }

            Text(vm.resolvedHeadline)
                .font(.title.weight(.medium))
                .foregroundStyle(DSColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Messages

    @ViewBuilder
    private var messagesSection: some View {
        if vm.isLoading && vm.visibleMessages.isEmpty {
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
        } else {
            ForEach(vm.visibleMessages) { message in
                Text(message.text)
                    .font(.title3.weight(message.role == .coach ? .medium : .regular))
                    .foregroundStyle(message.role == .coach ? coachColor : DSColors.textPrimary)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        if let errorMessage = vm.errorMessage, !errorMessage.isEmpty {
            Text(errorMessage)
                .font(.footnote.weight(.medium))
                .foregroundStyle(DSColors.error)
                .lineSpacing(2)
                .padding(.top, 2)
        }
    }

    // MARK: - Colors

    private var coachColor: Color {
        Color(red: 0.78, green: 0.64, blue: 0.92)
    }
}

#Preview("Habit Reflection Detail") {
    NavigationStack {
        HabitReflectionDetailView(
            viewModel: HabitReflectionDetailViewModel(
                reflection: HabitReflectionSummary(
                    id: UUID(),
                    habitId: UUID(),
                    userId: UUID(),
                    question: "How did the goal go?",
                    headline: "I struggled with focus",
                    note: "I had too many context switches.",
                    createdAt: Date.now,
                    updatedAt: Date.now,
                    messageCount: 2
                ),
                habitName: "Work Session",
                habitEmoji: "🧠",
                repository: PreviewHabitReflectionRepository(),
                sessionProvider: PreviewAuthSessionProvider()
            )
        )
    }
    .preferredColorScheme(.dark)
}

// MARK: - Preview Mocks

private struct PreviewAuthSessionProvider: AuthSessionProviding {
    func getCurrentSession() -> UserSession? {
        UserSession(userId: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!, email: "preview@tunnel.vision")
    }
}

private struct PreviewHabitReflectionRepository: HabitReflectionRepositoryProtocol {
    func fetchReflections(userId: UUID, habitId: UUID, limit: Int) async throws -> [HabitReflectionSummary] {
        []
    }

    func fetchReflectionDetail(userId: UUID, reflectionId: UUID) async throws -> HabitReflectionDetail {
        HabitReflectionDetail(
            id: reflectionId,
            habitId: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            userId: userId,
            question: "How did the goal go?",
            headline: "I struggled with focus",
            note: "",
            createdAt: Date.now,
            updatedAt: Date.now,
            messages: [
                HabitReflectionMessage(
                    id: UUID(),
                    reflectionId: reflectionId,
                    role: .coach,
                    text: "You named the challenge clearly. What is the smallest start ritual you can repeat tomorrow?",
                    orderIndex: 0,
                    createdAt: Date.now
                ),
                HabitReflectionMessage(
                    id: UUID(),
                    reflectionId: reflectionId,
                    role: .user,
                    text: "I can open the task list and do one 5-minute step.",
                    orderIndex: 1,
                    createdAt: Date.now
                )
            ]
        )
    }

    func createReflection(_ request: HabitReflectionCreateRequest) async throws -> HabitReflectionSummary {
        HabitReflectionSummary(
            id: UUID(),
            habitId: request.habitId,
            userId: request.userId,
            question: request.question,
            headline: request.headline,
            note: request.note,
            createdAt: Date.now,
            updatedAt: Date.now,
            messageCount: request.messages.count
        )
    }

    func deleteReflection(userId: UUID, reflectionId: UUID) async throws { }
}
