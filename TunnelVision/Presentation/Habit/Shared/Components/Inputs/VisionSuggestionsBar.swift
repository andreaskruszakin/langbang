import SwiftUI

// MARK: - Vision Suggestion Model

struct VisionSuggestion: Identifiable, Hashable {
    let id = UUID()
    let emoji: String
    let name: String
    let category: String
}

// MARK: - Vision Suggestions Data

enum VisionSuggestionsData {
    static let all: [VisionSuggestion] = [
        // Health & Fitness
        VisionSuggestion(emoji: "💪", name: "Get Fit", category: "Health & Fitness"),
        VisionSuggestion(emoji: "🏆", name: "Peak Health", category: "Health & Fitness"),
        VisionSuggestion(emoji: "⚖️", name: "Lose Weight", category: "Health & Fitness"),
        VisionSuggestion(emoji: "🏋️", name: "Build Muscle", category: "Health & Fitness"),
        VisionSuggestion(emoji: "🏃", name: "Run Marathon", category: "Health & Fitness"),
        
        // Career & Money
        VisionSuggestion(emoji: "📈", name: "Career Growth", category: "Career & Money"),
        VisionSuggestion(emoji: "💰", name: "Financial Freedom", category: "Career & Money"),
        VisionSuggestion(emoji: "🚀", name: "Start Business", category: "Career & Money"),
        VisionSuggestion(emoji: "🎓", name: "Learn Skills", category: "Career & Money"),
        VisionSuggestion(emoji: "💼", name: "Side Hustle", category: "Career & Money"),
        
        // Personal Growth
        VisionSuggestion(emoji: "✨", name: "Better Me", category: "Personal Growth"),
        VisionSuggestion(emoji: "📚", name: "Daily Learning", category: "Personal Growth"),
        VisionSuggestion(emoji: "🧠", name: "Mental Health", category: "Personal Growth"),
        VisionSuggestion(emoji: "📋", name: "Be Organized", category: "Personal Growth"),
        VisionSuggestion(emoji: "🌅", name: "Morning Routine", category: "Personal Growth"),
        
        // Relationships
        VisionSuggestion(emoji: "❤️", name: "Strong Relationships", category: "Relationships"),
        VisionSuggestion(emoji: "⏰", name: "Quality Time", category: "Relationships"),
        VisionSuggestion(emoji: "👨‍👩‍👧", name: "Better Parent", category: "Relationships"),
        VisionSuggestion(emoji: "🤝", name: "Social Life", category: "Relationships"),
        
        // Lifestyle
        VisionSuggestion(emoji: "⚖️", name: "Balanced Life", category: "Lifestyle"),
        VisionSuggestion(emoji: "🎯", name: "Productive Days", category: "Lifestyle"),
        VisionSuggestion(emoji: "🎨", name: "Creative Projects", category: "Lifestyle"),
        VisionSuggestion(emoji: "✈️", name: "Travel More", category: "Lifestyle"),
        VisionSuggestion(emoji: "🌿", name: "Eco-Friendly", category: "Lifestyle"),
        
        // Wellness
        VisionSuggestion(emoji: "😌", name: "Stress-Free", category: "Wellness"),
        VisionSuggestion(emoji: "😴", name: "Sleep Better", category: "Wellness"),
        VisionSuggestion(emoji: "🧘", name: "Healthy Mind", category: "Wellness"),
        VisionSuggestion(emoji: "💆", name: "Self-Care", category: "Wellness"),
    ]
    
    /// Filters suggestions by query text (case-insensitive)
    static func filtered(by query: String) -> [VisionSuggestion] {
        let trimmed = query.trimmed.lowercased()
        guard !trimmed.isEmpty else { return all }
        return all.filter { $0.name.lowercased().contains(trimmed) }
    }
}

// MARK: - Vision Suggestions Bar View

/// Horizontal scrollable bar of vision suggestion chips. Shows when keyboard is visible.
struct VisionSuggestionsBar: View {
    let query: String
    let onSelect: (VisionSuggestion) -> Void
    
    @State private var isVisible = false
    
    private var suggestions: [VisionSuggestion] {
        VisionSuggestionsData.filtered(by: query)
    }
    
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
                    suggestionChip(suggestion)
                        .opacity(isVisible ? 1 : 0)
                        .scaleEffect(isVisible ? 1 : 0.85)
                        .animation(
                            .spring(response: 0.35, dampingFraction: 0.75)
                            .delay(Double(index) * 0.02),
                            value: isVisible
                        )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden, axes: .horizontal)
        .onAppear {
            isVisible = true
        }
        .onChange(of: query) {
            // Re-animate when query changes (filtering)
            isVisible = false
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.05))
                isVisible = true
            }
        }
    }
    
    // MARK: - Chip View
    
    private func suggestionChip(_ suggestion: VisionSuggestion) -> some View {
        Button {
            onSelect(suggestion)
        } label: {
            HStack(spacing: 6) {
                Text(suggestion.emoji)
                Text(suggestion.name)
                    .font(.system(.subheadline, weight: .medium))
            }
            .foregroundStyle(.white.opacity(0.9))
            .modifier(ChipBackgroundModifier())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Chip Background Modifier

private struct ChipBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                        .glassEffect(.regular.tint(Color.white.opacity(0.05)), in: Capsule())
                )
        } else {
            content
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.1))
                )
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
        }
    }
}

// MARK: - Preview

#Preview {
    VStack {
        VisionSuggestionsBar(query: "", onSelect: { _ in })
        VisionSuggestionsBar(query: "fit", onSelect: { _ in })
        VisionSuggestionsBar(query: "daily", onSelect: { _ in })
    }
    .background(Color.black)
    .preferredColorScheme(.dark)
}
