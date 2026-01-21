import SwiftUI

private let reorderHabitsBackground = Color(red: 0.10588, green: 0.10588, blue: 0.1106).opacity(0.7)

// MARK: - Reorder Habits View

/// Sheet view for reordering habits via drag and drop.
/// Top = most important, Bottom = least important.
struct ReorderHabitsView: View {
    @Environment(\.dismiss) private var dismiss

    @StateObject private var viewModel: ReorderHabitsViewModel
    let onSave: ([UUID]) -> Void

    init(
        habits: [HabitOrderItem],
        loadHabits: (() async -> [HabitOrderItem])? = nil,
        onSave: @escaping ([UUID]) -> Void
    ) {
        _viewModel = StateObject(wrappedValue: ReorderHabitsViewModel(habits: habits, loadHabits: loadHabits))
        self.onSave = onSave
    }

    var body: some View {
        ZStack {
            reorderHabitsBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                if viewModel.isLoading {
                    loadingState
                } else if viewModel.orderedHabits.isEmpty {
                    emptyState
                } else {
                    content
                }
            }
        }
        .navigationTitle("Reorder Habits")
        .toolbarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .onAppear { viewModel.onAppear() }
    }

    // MARK: - Content

    private var content: some View {
        ZStack {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(viewModel.orderedHabits) { item in
                        HabitReorderRowContent(emoji: item.emoji, title: item.title)
                            .padding(.horizontal, 16)
                            .contentShape(Rectangle())
                            .offset(y: viewModel.dragOffset(for: item.id))
                            .opacity(viewModel.draggingId == item.id ? 0 : 1)
                            .background(
                                GeometryReader { proxy in
                                    Color.clear
                                        .preference(
                                            key: HabitRowFrameKey.self,
                                            value: [item.id: proxy.frame(in: .named("reorderList"))]
                                        )
                                }
                            )
                            .highPriorityGesture(dragGesture(for: item))
                    }
                    Color.clear.frame(height: 12)
                }
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)

            draggingOverlay
        }
        .coordinateSpace(name: "reorderList")
        .onPreferenceChange(HabitRowFrameKey.self) { viewModel.updateRowFrames($0) }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("No habits yet")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text("Create your first habit to start organizing")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var loadingState: some View {
        VStack {
            Spacer()
            HabitsLoadingView()
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Actions

    private func handleDone() {
        viewModel.saveOrderIfNeeded(onSave)
        dismiss()
    }

    private func dragGesture(for item: HabitOrderItem) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("reorderList"))
            .onChanged { value in
                viewModel.handleDragChanged(
                    itemId: item.id,
                    locationY: value.location.y,
                    translationHeight: value.translation.height
                )
            }
            .onEnded { _ in
                viewModel.handleDragEnded()
            }
    }

    @ViewBuilder
    private var draggingOverlay: some View {
        if let draggingId = viewModel.draggingId,
           let item = viewModel.orderedHabits.first(where: { $0.id == draggingId }),
           let frame = viewModel.rowFrames[draggingId] {
            HabitReorderRowContent(emoji: item.emoji, title: item.title)
                .padding(.horizontal, 16)
                .scaleEffect(viewModel.isSettling ? 0.98 : 1.04)
                .shadow(color: .black.opacity(0.35), radius: 12, x: 0, y: 6)
                .position(x: frame.midX, y: viewModel.currentDragMidY)
                .zIndex(20)
                .allowsHitTesting(false)
                .animation(.spring(response: 0.35, dampingFraction: 0.9), value: viewModel.isSettling)
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(action: { dismiss() }) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .semibold))
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            if #available(iOS 26.0, *) {
                Button(action: handleDone) {
                    Text("Done")
                        .foregroundStyle(.white)
                }
                .buttonStyle(.glassProminent)
                .tint(.blue)
                .disabled(!viewModel.hasChanges)
            } else {
                Button(action: handleDone) {
                    Text("Done")
                        .foregroundStyle(.white)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .disabled(!viewModel.hasChanges)
            }
        }
    }
}

// MARK: - Row Frame Preference

private struct HabitRowFrameKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]

    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

// MARK: - SwiftUI Row Content (Uses Design System)

/// SwiftUI content for the reorder row, using the design system's glassCard modifier.
struct HabitReorderRowContent: View {
    let emoji: String
    let title: String

    var body: some View {
        HStack(spacing: 12) {
            // Emoji
            Text(emoji)
                .font(.title2)

            // Title
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer()

            Image(systemName: "line.3.horizontal")
                .font(.body.weight(.medium))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, CardTokens.padding)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(style: .interactive)
    }
}

// MARK: - Preview

#Preview("Reorder Habits") {
    NavigationStack {
        ReorderHabitsView(
            habits: [
                HabitOrderItem(id: UUID(), emoji: "📖", title: "Read"),
                HabitOrderItem(id: UUID(), emoji: "⭐️", title: "Meditate"),
                HabitOrderItem(id: UUID(), emoji: "🍶", title: "Drink Water"),
                HabitOrderItem(id: UUID(), emoji: "✏️", title: "Journal")
            ],
            onSave: { _ in }
        )
    }
    .preferredColorScheme(.dark)
}
