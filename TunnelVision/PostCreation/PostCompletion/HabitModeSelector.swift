import SwiftUI

struct SegmentedTab: Identifiable {
    var id: Int
    var title: String
    var size: CGSize = .zero
}

// Custom glass segmented control with drag-expand behavior - inspired by CustomSegmentedControl
struct HabitModeSelector: View {
    struct Item: Identifiable, Equatable { let id: UUID; let title: String }

    let items: [Item]
    let selectedId: UUID?
    let onSelect: (UUID) -> Void
    let onBeginDrag: () -> Void
    let onUpdateDrag: (CGFloat) -> Void
    let onEndDrag: (CGFloat) -> Void
    let isExpanded: Bool
    
    // Internal state using index-based approach like CustomSegmentedControl
    @State private var tabs: [SegmentedTab] = []
    @State private var activeIndex: Int?
    @State private var centerPadding: CGFloat = 120 // Start with reasonable default to prevent initial jump
    @State private var hasInitializedSize: Bool = false
    
    // Gesture Properties
    @State private var dragOffset: CGFloat = 0
    @State private var lastDrag: CGFloat?
    @GestureState private var isActive: Bool = false
    
    private let horizontalPadding: CGFloat = 0
    private let pillHeight: CGFloat = 50
    
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach($tabs) { $tab in
                        Text(tab.title)
                            .font(.system(size: 17, weight: .regular))
                            .textCase(.uppercase)
                            .foregroundStyle(activeIndex == tab.id ? .yellow : .white)
                            .padding(.horizontal, 15)
                            .frame(height: 45)
                            .frame(maxHeight: .infinity)
                            .onGeometryChange(for: CGSize.self) {
                                $0.size
                            } action: { newValue in
                                tab.size = newValue
                                // Update centerPadding immediately when the active tab's size is measured
                                if tab.id == activeIndex && newValue.width > 0 && !hasInitializedSize {
                                    centerPadding = newValue.width
                                    hasInitializedSize = true
                                }
                            }
                    }
                }
                .scrollTargetLayout()
            }
            .safeAreaPadding(.horizontal, (size.width - centerPadding) / 2)
            .scrollPosition(id: $activeIndex, anchor: .center)
            .scrollDisabled(true)
            .scrollClipDisabled()
            .scrollIndicators(.hidden)
            .background {
                Capsule()
                    .fill(.gray.opacity(isActive ? 0 : 0.3))
                    .padding(.horizontal, isActive ? -50 : 0)
            }
            .mask {
                Capsule()
                    .padding(.horizontal, isActive ? -50 : 0)
            }
            .animation(.interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: 0), value: isActive)
            
            // Glass indicator overlay
            IndicatorScrollView(size)
                .frame(width: centerPadding)
                .clipShape(.capsule)
                .glassEffect()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .sensoryFeedback(.selection, trigger: activeIndex)
        }
        .frame(height: pillHeight)
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($isActive, body: { _, out, _ in
                    out = true
                })
                .onChanged({ value in
                    onBeginDrag()
                    if let lastDrag {
                        // Invert the drag direction: negative translation (drag left) = positive offset = next item
                        let xOffset = -value.translation.width + lastDrag
                        dragOffset = xOffset
                        
                        let index = Int(dragOffset / 50)
                        let cappedIndex = max(0, min(tabs.count - 1, index))
                        guard activeIndex != cappedIndex else { return }
                        
                        withAnimation(.interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: 0)) {
                            activeIndex = cappedIndex
                            centerPadding = tabs[cappedIndex].size.width
                        }
                    } else {
                        lastDrag = dragOffset
                    }
                    onUpdateDrag(value.translation.width)
                }).onEnded({ value in
                    lastDrag = nil
                    if activeIndex == 0 {
                        dragOffset = 0
                    }
                    
                    if activeIndex == tabs.count - 1 {
                        dragOffset = (CGFloat(tabs.count - 1) * 50) + 25
                    }
                    onEndDrag(value.predictedEndTranslation.width)
                })
        )
        .onChange(of: isActive, { oldValue, newValue in
            withAnimation(.interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: 0)) {
                // gestureStatus callback if needed
            }
        })
        .task {
            setupTabs()
        }
        .onChange(of: items) { _, _ in
            setupTabs()
        }
        .onChange(of: selectedId) { _, newValue in
            // Sync external selection to internal activeIndex
            if let newId = newValue,
               let idx = items.firstIndex(where: { $0.id == newId }),
               activeIndex != idx {
                withAnimation(.interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: 0)) {
                    activeIndex = idx
                    if idx < tabs.count {
                        centerPadding = tabs[idx].size.width
                    }
                }
            }
        }
        .onChange(of: activeIndex) { _, newValue in
            // Sync internal activeIndex to external selection
            if let idx = newValue, idx < items.count {
                let itemId = items[idx].id
                if selectedId != itemId {
                    onSelect(itemId)
                }
                // Update centerPadding when activeIndex changes
                if idx < tabs.count && tabs[idx].size.width > 0 {
                    withAnimation(.interpolatingSpring(duration: 0.25, bounce: 0, initialVelocity: 0)) {
                        centerPadding = tabs[idx].size.width
                    }
                }
            }
        }
    }
    
    private func setupTabs() {
        // Estimate initial width based on title length for immediate display (prevents jump)
        tabs = items.enumerated().map { index, item in
            // Rough estimate: ~10pt per character + 30pt padding
            let estimatedWidth = CGFloat(item.title.count) * 10 + 30
            return SegmentedTab(id: index, title: item.title, size: CGSize(width: estimatedWidth, height: 45))
        }
        
        // Set initial active index
        if activeIndex == nil {
            if let selectedId = selectedId,
               let idx = items.firstIndex(where: { $0.id == selectedId }) {
                activeIndex = idx
                // Use estimated width immediately
                centerPadding = tabs[idx].size.width
            } else {
                activeIndex = 0
                if !tabs.isEmpty {
                    centerPadding = tabs[0].size.width
                }
            }
        }
        
        // Reset flag so actual measured size can be applied
        hasInitializedSize = false
    }
    
    @ViewBuilder
    func IndicatorScrollView(_ size: CGSize) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(tabs) { tab in
                    Text(tab.title)
                        .font(.system(size: 17, weight: .regular))
                        .textCase(.uppercase)
                        .foregroundStyle(.yellow)
                        .padding(.horizontal, 15)
                        .frame(height: 45)
                        .frame(maxHeight: .infinity)
                }
            }
            .scrollTargetLayout()
        }
        .safeAreaPadding(.horizontal, (size.width - centerPadding) / 2)
        .scrollPosition(id: $activeIndex, anchor: .center)
        .scrollDisabled(true)
        .scrollClipDisabled()
        .scrollIndicators(.hidden)
    }
}

// Glass effect modifier
extension View {
    @ViewBuilder
    func glassEffect() -> some View {
        if #available(iOS 26.0, *) {
            self.modifier(GlassEffectModifier())
        } else {
            self
                .background(.ultraThinMaterial)
                .overlay(Capsule().stroke(Color.white.opacity(0.25)))
        }
    }
}

@available(iOS 26.0, *)
struct GlassEffectModifier: ViewModifier {
    func body(content: Content) -> some View {
        content.glassEffect(.regular, in: Capsule())
    }
}

#Preview {
    let items: [HabitModeSelector.Item] = [
        .init(id: UUID(), title: "🏃 RUN"),
        .init(id: UUID(), title: "📚 READ BOOKS"),
        .init(id: UUID(), title: "💧 HYDRATE"),
        .init(id: UUID(), title: "🏋️ GYM")
    ]
    return ZStack {
        Color.black.ignoresSafeArea()
        HabitModeSelector(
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
}
