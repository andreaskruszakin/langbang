import Foundation
import SwiftUI

// ViewModel for PostCompletionView: loads habits, manages selection and selector state
final class PostCompletionViewModel: ObservableObject {
    struct HabitItem: Identifiable, Equatable {
        let id: UUID
        let visionId: UUID
        let title: String // emoji + ACTION
    }

    @Published var habitItems: [HabitItem] = []
    @Published var selectedVisionId: UUID?
    @Published var isExpanded: Bool = false
    @Published var dragX: CGFloat = 0

    @AppStorage("pc_lastVisionId") private var lastVisionIdString: String = ""

    func loadHabits() {
        Task {
            do {
                let rows = try await SupabaseManager.shared.habitsService.listHabits()
                let items: [HabitItem] = rows.compactMap { row in
                    guard let vid = row.id else { return nil }
                    let emoji = (row.emoji ?? "").trimmingCharacters(in: .whitespaces)
                    let action = row.action.uppercased()
                    let label = (emoji.isEmpty ? action : "\(emoji) \(action)")
                    return HabitItem(id: vid, visionId: vid, title: label)
                }
                await MainActor.run {
                    self.habitItems = items
                    if let saved = UUID(uuidString: self.lastVisionIdString), items.contains(where: { $0.visionId == saved }) {
                        self.selectedVisionId = saved
                    } else {
                        self.selectedVisionId = items.first?.visionId
                    }
                }
            } catch {
                // Swallow for now; view can show empty selector
            }
        }
    }

    func selectVision(_ visionId: UUID) {
        guard selectedVisionId != visionId else { return }
        selectedVisionId = visionId
        lastVisionIdString = visionId.uuidString
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func beginDrag() { withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { isExpanded = true } }
    func updateDrag(_ translation: CGFloat) { dragX = translation }
    func endDrag(predicted: CGFloat) {
        // Snap back collapsed; selection is kept as chosen via onSelect
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            isExpanded = false
            dragX = 0
        }
    }
}


