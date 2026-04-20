import SwiftUI
import FamilyControls
import ManagedSettings

struct RequestDetailView: View {
    let request: UnlockRequest
    let viewModel: LimitsViewModel
    let showPreviewTopGlow: Bool       // preview-only: adds the aurora blur used on the Habits dashboard

    @Environment(\.dismiss) private var dismiss
    @State private var response: String

    init(
        request: UnlockRequest,
        viewModel: LimitsViewModel,
        initialResponse: String = "",
        showPreviewTopGlow: Bool = false
    ) {
        self.request = request
        self.viewModel = viewModel
        self.showPreviewTopGlow = showPreviewTopGlow
        self._response = State(initialValue: initialResponse)
    }

    private var completedCount: Int {
        request.senderHabits.filter(\.isCompleted).count
    }

    private var totalCount: Int {
        request.senderHabits.count
    }

    private var isOutgoing: Bool {
        request.direction == .outgoing
    }

    /// First word of the sender's display name, falling back to the full string.
    /// Used to personalize the habits header (e.g. "David's progress today").
    private var senderFirstName: String {
        let trimmed = request.senderName.trimmingCharacters(in: .whitespaces)
        return trimmed.split(separator: " ").first.map(String.init) ?? trimmed
    }

    private var habitsSectionTitle: String {
        senderFirstName.isEmpty ? "Their progress today" : "\(senderFirstName)'s progress today"
    }

    var body: some View {
        Group {
            if isOutgoing {
                outgoingContent
            } else {
                incomingContent
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if isOutgoing {
                ToolbarItem(placement: .principal) {
                    outgoingToolbarTitle
                }
            }
        }
        .background(alignment: .top) {                      // preview-only blur sits between content and appBackground
            if showPreviewTopGlow {
                RequestDetailPreviewTopFluidLight()
            }
        }
        .appBackground()
    }

    private var incomingContent: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    profileHeader
                    requestInfoCard
                    todaysHabitsSection
                }
                .padding(.horizontal, DSSpacing.screenPadding)
                .padding(.top, 24)
                .padding(.bottom, 160)    // room for the last habit card to scroll above the action buttons + gradient
            }
            .scrollIndicators(.hidden)

            if request.status == .pending {
                actionButtons             // overlayed on top of the scroll view so content fades through the gradient
            }
        }
    }

    private var outgoingContent: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    outgoingSummaryCard
                    recipientsSection
                }
                .padding(.horizontal, DSSpacing.screenPadding)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            if request.status == .pending {
                cancelRequestButton
            }
        }
    }

    private var outgoingToolbarTitle: some View {
        HStack(spacing: 10) {
            Text("Request for")
                .font(.headline.weight(.semibold))
                .foregroundStyle(DSColors.textPrimary)

            if applicationToken != nil || categoryToken != nil {
                requestedAppIcon(size: 28, cornerRadius: 7)
            }
        }
    }

    // MARK: - Incoming Header

    private var profileHeader: some View {
        HStack(spacing: 16) {
            AvatarView(
                userId: request.senderId,
                fallbackURL: request.senderAvatarURL,
                size: .l,
                border: .double(),
                accessibilityLabel: request.senderName
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(request.senderName)
                    .font(.system(.title2, weight: .semibold))
                    .foregroundStyle(.white)

                HStack(spacing: 6) {
                    Image(systemName: detailStatusIcon)
                        .font(.caption.weight(.semibold))

                    Text(detailStatusText)
                        .font(.subheadline)
                }
                .foregroundStyle(DSColors.textSecondary)
            }

            Spacer()
        }
    }

    // MARK: - Incoming Request Info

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

            if request.status == .pending {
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

    // MARK: - Outgoing Summary

    private var outgoingSummaryCard: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Outgoing Request")
                        .font(.system(.title2, weight: .semibold))
                        .foregroundStyle(DSColors.textPrimary)

                    Text("Time Requested: \(request.timeRequested) min")
                        .font(.system(.title3, weight: .regular))
                        .foregroundStyle(DSColors.textSecondary)
                }

                Spacer(minLength: 12)

                Text(relativeTime)
                    .font(.system(.title3, weight: .regular))
                    .foregroundStyle(DSColors.textSecondary)
            }
            .padding(CardTokens.padding)

            StyledDivider()

            VStack(alignment: .leading, spacing: 12) {
                Text("Plea")
                    .font(.system(.title3, weight: .regular))
                    .foregroundStyle(DSColors.textSecondary)

                Text(request.plea)
                    .font(.system(.title2, weight: .regular))
                    .foregroundStyle(DSColors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(CardTokens.padding)
        }
        .glassCard()
    }

    private var recipientsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recipients")
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(DSColors.textSecondary)

            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    Text(request.senderName)
                        .font(.system(.title2, weight: .regular))
                        .foregroundStyle(DSColors.textPrimary)

                    Spacer()

                    Text(recipientStatusText)
                        .font(.system(.title2, weight: .regular))
                        .foregroundStyle(recipientStatusColor)
                }
                .padding(CardTokens.padding)

                if let responseMessage = request.responseMessage,
                   !responseMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    StyledDivider()

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Their response")
                            .font(DSTypography.caption)
                            .foregroundStyle(DSColors.textSecondary)

                        Text(responseMessage)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(DSColors.textPrimary)
                            .italic()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CardTokens.padding)
                }
            }
            .glassCard()
        }
    }

    private var cancelRequestButton: some View {
        ActionButton(
            title: "Cancel Request",
            icon: "xmark",
            style: .primary,
            tintColor: .red,
            foregroundColor: .white
        ) {
            Task { @MainActor in
                let didCancel = await viewModel.cancelRequest(request)
                if didCancel {
                    dismiss()
                }
            }
        }
        .padding(.horizontal, DSSpacing.screenPadding)
        .padding(.vertical, 16)
    }

    // MARK: - Today's Habits

    @ViewBuilder
    private var todaysHabitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(habitsSectionTitle)                        // "David's progress today" (falls back to "Their progress today")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)                               // guard against long names breaking the layout
                        .minimumScaleFactor(0.85)

                    Spacer()

                    Text("\(completedCount)/\(totalCount)")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(.gray)
                }

                Text("Check if they've earned their screen time")   // singular "they" keeps subtitle gender-neutral
                    .font(DSTypography.caption)
                    .foregroundStyle(DSColors.textSecondary)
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

    // MARK: - Incoming Action Buttons

    @State private var isActioning = false

    private var actionButtons: some View {
        HStack(spacing: 12) {
            ActionButton(
                title: "Deny",
                icon: "xmark",
                style: .primary,
                isDisabled: isActioning,
                tintColor: Color(red: 0.63, green: 0.09, blue: 0.11),   // rgba(161, 24, 28, 1)
                foregroundColor: .white
            ) {
                guard !isActioning else { return }
                isActioning = true
                Task { @MainActor in
                    let didDeny = await viewModel.denyRequest(request, responseMessage: response.isEmpty ? nil : response)
                    isActioning = false
                    if didDeny {
                        dismiss()
                    }
                }
            }

            ActionButton(
                title: "Approve",
                icon: "checkmark",
                style: .primary,
                isDisabled: isActioning,
                tintColor: Color(red: 0, green: 0.45, blue: 0.22),     // rgba(0, 115, 57, 1)
                foregroundColor: .white
            ) {
                guard !isActioning else { return }
                isActioning = true
                Task { @MainActor in
                    let didApprove = await viewModel.approveRequest(request, responseMessage: response.isEmpty ? nil : response)
                    isActioning = false
                    if didApprove {
                        dismiss()
                    }
                }
            }
        }
        .padding(.horizontal, DSSpacing.screenPadding)      // side insets
        .padding(.top, 100)                                  // tall enough for a smooth fade above the buttons
        .padding(.bottom, 16)                                // bottom inset
        .background(                                         // transparent -> black gradient behind the action row
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0),   location: 0.0),
                    .init(color: .black.opacity(0.4), location: 0.35),
                    .init(color: .black,              location: 0.75),
                    .init(color: .black,              location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            .ignoresSafeArea(edges: .bottom)                 // extend gradient into the home-indicator area so it hugs the screen edge
        )
    }

    private var detailStatusText: String {
        switch request.status {
        case .pending:
            return "Begging"
        case .approved:
            return "Approved"
        case .denied:
            return "Denied"
        }
    }

    private var detailStatusIcon: String {
        switch request.status {
        case .pending:
            return "bubble.left.and.bubble.right.fill"
        case .approved:
            return "checkmark.circle.fill"
        case .denied:
            return "xmark.circle.fill"
        }
    }

    private var relativeTime: String {
        let interval = Date.now.timeIntervalSince(request.date)
        if interval < 60 { return "now" }
        let minutes = Int(interval / 60)
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }
        return "\(hours / 24)d ago"
    }

    private var recipientStatusText: String {
        switch request.status {
        case .pending:
            return "Pending"
        case .approved:
            return "Approved"
        case .denied:
            return "Denied"
        }
    }

    private var recipientStatusColor: Color {
        switch request.status {
        case .pending:
            return .orange
        case .approved:
            return .green
        case .denied:
            return .red
        }
    }

    @ViewBuilder
    private func requestedAppIcon(size: CGFloat, cornerRadius: CGFloat) -> some View {
        if let token = applicationToken {
            Label(token)
                .labelStyle(.iconOnly)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else if let token = categoryToken {
            Label(token)
                .labelStyle(.iconOnly)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }

    private var applicationToken: ApplicationToken? {
        guard let base64 = request.requestedApplicationToken else { return nil }
        return FamilyActivityUtils.decodeAppTokens(from: [base64]).first
    }

    private var categoryToken: ActivityCategoryToken? {
        guard let base64 = request.requestedCategoryToken else { return nil }
        return FamilyActivityUtils.decodeCategoryTokens(from: [base64]).first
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
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(habit.isCompleted ? .white : .white.opacity(0.5))
                    .strikethrough(habit.isCompleted)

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

// MARK: - Preview Top Glow

/// Preview-only top blur, copied from `HabitsTopFluidLight` in HabitsMainView so we can use it
/// for App Store screenshots without affecting the production RequestDetailView.
/// Opt-in via `RequestDetailView(…, showPreviewTopGlow: true)` — defaults off in every real
/// call site.
private struct RequestDetailPreviewTopFluidLight: View {
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.82, green: 0.94, blue: 1), location: 0),
                    .init(color: Color(red: 0.38, green: 0.43, blue: 0.45).opacity(0), location: 1)
                ],
                startPoint: UnitPoint(x: 0.5, y: 0),
                endPoint: UnitPoint(x: 0.5, y: 1)
            )
            .frame(maxWidth: .infinity)
            .frame(height: 268)
            .blur(radius: 72.45)
            .opacity(0.26)

            LinearGradient(
                colors: [.clear, .black.opacity(0.45), .black.opacity(0.92), .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(maxWidth: .infinity)
            .frame(height: 320)
        }
        .mask(
            LinearGradient(
                colors: [.white, .white.opacity(0.9), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .frame(height: 320)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}

// MARK: - Previews

#Preview("Request Detail - Incoming") {
    let factory = MockAppContainer()
    NavigationStack {
        RequestDetailView(
            request: LimitsViewModel.preview().incomingRequests[0],
            viewModel: .preview(),
            initialResponse: "nah bro go read the book",
            showPreviewTopGlow: true                        // only set in previews — adds the aurora blur for App Store shots
        )
    }
    .environment(factory.avatarStore)
    .environment(factory.imageCache as? ImageCache ?? ImageCache())
    .preferredColorScheme(.dark)
}

#Preview("Request Detail - Outgoing") {
    let factory = MockAppContainer()
    NavigationStack {
        RequestDetailView(
            request: LimitsViewModel.preview().outgoingRequests[0],
            viewModel: .preview()
        )
    }
    .environment(factory.avatarStore)
    .environment(factory.imageCache as? ImageCache ?? ImageCache())
    .preferredColorScheme(.dark)
}
