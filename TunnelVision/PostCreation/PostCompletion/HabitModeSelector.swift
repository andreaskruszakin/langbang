import SwiftUI

// Custom glass segmented control with drag-expand behavior
struct HabitModeSelector: View {
    struct Item: Identifiable, Equatable { let id: UUID; let title: String }

    let items: [Item]
    let selectedId: UUID?
    let onSelect: (UUID) -> Void
    let onBeginDrag: () -> Void
    let onUpdateDrag: (CGFloat) -> Void
    let onEndDrag: (CGFloat) -> Void
    let isExpanded: Bool

    @GestureState private var dragTranslation: CGFloat = 0

    private var collapsedWidthRatio: CGFloat { 1.0 }
    private let pillHeight: CGFloat = 50
    @State private var selectedPillWidth: CGFloat = 96
    @State private var snapSelection: UUID?
    @State private var centeredMidX: CGFloat = 0
    @State private var centerChipId: UUID?
    @State private var isDragging: Bool = false

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let collapsedWidth = width * collapsedWidthRatio

            ZStack(alignment: .topLeading) {
                let baseBg = Color(red: 0.07843, green: 0.07843, blue: 0.07843)
                let dragProgress = min(max(abs(dragTranslation) / 60, 0), 1)
                RoundedRectangle(cornerRadius: 0)
                    .fill(baseBg.opacity(1 - dragProgress))

                // Center glass pill that adapts to selected text width
                if let _ = selectedId {
                    let base = selectedPillWidth
                    let glassWidth = max(70, min(base, width - 24))
                    Group {
                        if #available(iOS 26.0, *) {
                            Capsule().glassEffect(.clear, in: Capsule())
                                .opacity(0.4)
                        } else {
                            Capsule()
                                .fill(.ultraThinMaterial)
                                .overlay(Capsule().stroke(Color.white.opacity(0.25)))
                        }
                    }
                    .frame(width: glassWidth, height: pillHeight - 6)
                    .position(x: (centeredMidX == 0 ? width / 2 : centeredMidX), y: pillHeight / 2)
                    .allowsHitTesting(false)
                    .zIndex(1)
                }
                // Vignette overlay (centered horizontally)
                HStack(spacing: 0) {
                    LinearGradient(
                        colors: [Color.black.opacity(0.8 * (1 - dragProgress)), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: 56)

                    Spacer(minLength: 0)

                    LinearGradient(
                        colors: [.clear, Color.black.opacity(0.6 * (1 - dragProgress))],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: 56)
                }
                .mask(RoundedRectangle(cornerRadius: 0))
                .allowsHitTesting(false)
                .zIndex(0.5)
                .animation(.easeInOut(duration: 0.18), value: dragTranslation)

                // Scrollable items with paging/centering
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            let highlightedId = centerChipId ?? selectedId
                            let edgePadding = max(0, (width * 0.5) - 50)
                            Color.clear.frame(width: edgePadding)
                            ForEach(items) { item in
                                let isSelected = item.id == highlightedId
                                Text(item.title)
                                    .font(.system(size: 17, weight: .regular))
                                    .textCase(.uppercase)
                                    .foregroundStyle(isSelected ? Color.yellow : .primary)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .lineLimit(1)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(
                                        GeometryReader { proxy in
                                            Color.clear
                                                .preference(key: SelectedWidthKey.self, value: isSelected ? proxy.size.width : 0)
                                                .preference(key: ItemsFramesKey.self, value: [item.id: proxy.frame(in: .named("selector"))])
                                        }
                                    )
                                    .clipShape(Capsule())
                                    .contentShape(Capsule())
                                    .onTapGesture { onSelect(item.id) }
                                    .id(item.id)
                            }
                            Color.clear.frame(width: edgePadding)
                        }
                        .padding(.horizontal, 12)
                        .scrollTargetLayout()
                    }
                    .scrollIndicators(.never)
                    .contentMargins(.horizontal, max(0, (width * 0.5) - 50), for: .scrollContent)
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $snapSelection, anchor: .center)
                    .onChange(of: selectedId) { _, newValue in
                        guard let id = newValue else { return }
                        DispatchQueue.main.async {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { snapSelection = id }
                        }
                    }
                    .onChange(of: snapSelection) { _, newValue in
                        guard let id = newValue, id != selectedId else { return }
                        DispatchQueue.main.async {
                            onSelect(id)
                        }
                    }
                    .onPreferenceChange(ItemsFramesKey.self) { frames in
                        guard !isDragging else { return }
                        let controlCenterX = width / 2
                        if let best = frames.min(by: { abs($0.value.midX - controlCenterX) < abs($1.value.midX - controlCenterX) }) {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.95)) { snapSelection = best.key }
                        }
                    }
                }
                .mask(
                    RoundedRectangle(cornerRadius: 0)
                        .frame(width: isExpanded ? width : collapsedWidth)
                )
                .animation(.spring(response: 0.35, dampingFraction: 0.9), value: isExpanded)
                .onPreferenceChange(SelectedWidthKey.self) { w in
                    if w > 0 { selectedPillWidth = w }
                }
                .onPreferenceChange(ItemsFramesKey.self) { frames in
                    // Pick the chip whose center is closest to the control center
                    let controlCenterX = width / 2
                    if let best = frames.min(by: { abs($0.value.midX - controlCenterX) < abs($1.value.midX - controlCenterX) }) {
                        let measured = best.value.width
                        // add a tiny extra inset to keep emoji/text from hugging edges
                        let target = max(70, min(measured + 8, width - 24)) // +8 = 4pt padding each side
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) {
                            selectedPillWidth = target
                            centeredMidX = best.value.midX
                        }
                        centerChipId = best.key
                        // Keep the logical selection in sync so the centered chip turns yellow
                        if !isDragging, best.key != selectedId {
                            DispatchQueue.main.async {
                                onSelect(best.key)
                            }
                        }
                    }
                }
            }
            .coordinateSpace(name: "selector")
            .frame(width: width, height: pillHeight)
            .simultaneousGesture(
                DragGesture(minimumDistance: 5)
                    .updating($dragTranslation) { value, state, _ in
                        state = value.translation.width
                        onUpdateDrag(state)
                    }
                    .onChanged { _ in isDragging = true; onBeginDrag() }
                    .onEnded { value in
                        isDragging = false
                        // Decide next/prev selection by drag direction
                        let delta = value.predictedEndTranslation.width
                        if let currentId = selectedId, let idx = items.firstIndex(where: { $0.id == currentId }) {
                            var targetIndex = idx
                            if delta < -20 { targetIndex = min(idx + 1, items.count - 1) }
                            else if delta > 20 { targetIndex = max(idx - 1, 0) }
                            let targetId = items[targetIndex].id
                            if targetId != currentId { onSelect(targetId) }
                        }
                        onEndDrag(value.predictedEndTranslation.width)
                    }
            )
        }
        .frame(height: pillHeight)
    }
}

private struct SelectedWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

// Collect frames for all items in the selector coordinate space
private struct ItemsFramesKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]
    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

#Preview {
    let items: [HabitModeSelector.Item] = [
        .init(id: UUID(), title: "🏃 RUN"),
        .init(id: UUID(), title: "📚 READ"),
        .init(id: UUID(), title: "💧 HYDRATE")
    ]
    return HabitModeSelector(
        items: items,
        selectedId: items.first?.id,
        onSelect: { _ in },
        onBeginDrag: {},
        onUpdateDrag: { _ in },
        onEndDrag: { _ in },
        isExpanded: true
    )
    .padding()
}
