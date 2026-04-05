import SwiftUI

struct RequestDetailView: View {
    let request: UnlockRequest
    let viewModel: LimitsViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var response: String = ""

    private var completedCount: Int {
        request.senderHabits.filter(\.isCompleted).count
    }

    private var totalCount: Int {
        request.senderHabits.count
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    profileHeader
                    requestInfoCard
                    todaysHabitsSection
                }
                .padding(.horizontal, DSSpacing.screenPadding)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            if request.direction == .incoming && request.status == .pending {
                actionButtons
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .appBackground()
    }

    // MARK: - Profile Header

    private var profileHeader: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.blue)
                    .frame(width: AvatarSize.l.rawValue, height: AvatarSize.l.rawValue)

                Image(systemName: "person.fill")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(request.senderName)
                    .font(.system(.title2, weight: .semibold))
                    .foregroundStyle(.white)

                Text(request.senderUsername)
                    .font(.system(.subheadline, weight: .regular))
                    .foregroundStyle(.gray)
            }

            Spacer()
        }
    }

    // MARK: - Request Info

    private var requestInfoCard: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Time Requested")
                    .font(DSTypography.bodySmall)
                    .foregroundStyle(DSColors.textSecondary)
                Spacer()
                Text("\(request.timeRequested) min")
                    .font(DSTypography.headline)
                    .foregroundStyle(DSColors.textPrimary)
            }
            .padding(CardTokens.padding)

            StyledDivider()

            VStack(alignment: .leading, spacing: 4) {
                Text("Plea")
                    .font(DSTypography.caption)
                    .foregroundStyle(DSColors.textSecondary)

                Text(request.plea)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(DSColors.textPrimary)
                    .italic()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CardTokens.padding)

            if request.direction == .incoming && request.status == .pending {
                StyledDivider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Response (Optional)")
                        .font(DSTypography.caption)
                        .foregroundStyle(DSColors.textSecondary)

                    TextField("", text: $response, axis: .vertical)
                        .font(DSTypography.body)
                        .foregroundStyle(DSColors.textPrimary)
                        .lineLimit(3...6)
                        .textFieldStyle(.plain)
                }
                .padding(CardTokens.padding)
            }
        }
        .glassCard()
    }

    // MARK: - Today's Habits

    @ViewBuilder
    private var todaysHabitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Today's Habits")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)

                Spacer()

                Text("\(completedCount)/\(totalCount)")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(.gray)
            }

            if request.senderHabits.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "list.bullet.clipboard")
                        .font(.system(size: 28))
                        .foregroundStyle(DSColors.textTertiary)

                    Text("No habits shared")
                        .font(DSTypography.bodySmall)
                        .foregroundStyle(DSColors.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .glassCard()
            } else {
                VStack(spacing: 12) {
                    ForEach(request.senderHabits) { habit in
                        SenderHabitRow(habit: habit)
                    }
                }
            }
        }
        .padding(.top, 12)
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        HStack(spacing: 12) {
            ActionButton(title: "Approve", style: .primary, tintColor: .green) {
                viewModel.approveRequest(request, responseMessage: response.isEmpty ? nil : response)
                dismiss()
            }

            ActionButton(title: "Deny", style: .primary, tintColor: .red, foregroundColor: .white) {
                viewModel.denyRequest(request, responseMessage: response.isEmpty ? nil : response)
                dismiss()
            }
        }
        .padding(.horizontal, DSSpacing.screenPadding)
        .padding(.vertical, 16)
    }
}

// MARK: - Sender Habit Row

private struct SenderHabitRow: View {
    let habit: SenderHabit

    var body: some View {
        HStack(spacing: 12) {
            Text(habit.emoji)
                .font(.title2)

            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(habit.isCompleted ? .white : .white.opacity(0.5))
                    .strikethrough(habit.isCompleted, color: .white.opacity(0.4))

                Text(habit.subtitle)
                    .font(DSTypography.caption)
                    .foregroundStyle(.gray)
            }

            Spacer()

            completionIndicator
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .glassCard(style: .standard)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(habit.name), \(habit.isCompleted ? "completed" : "not completed")")
    }

    @ViewBuilder
    private var completionIndicator: some View {
        if habit.isCompleted {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(.green)
        } else {
            Circle()
                .stroke(Color.white.opacity(0.2), lineWidth: 2)
                .frame(width: 24, height: 24)
        }
    }
}

// MARK: - Previews

#Preview("Request Detail - Incoming") {
    NavigationStack {
        RequestDetailView(
            request: LimitsViewModel.preview().incomingRequests[0],
            viewModel: .preview()
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Request Detail - Sarah") {
    NavigationStack {
        RequestDetailView(
            request: LimitsViewModel.preview().incomingRequests[1],
            viewModel: .preview()
        )
    }
    .preferredColorScheme(.dark)
}
