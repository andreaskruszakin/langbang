import SwiftUI

// MARK: - Action Sheet Models

@MainActor
extension HabitDetailViewModel {
    
    enum ActionID: String, Identifiable {
        case viewInsights
        case reflections
        case buddyUp
        case leaveBuddy
        case start
        case complete
        case takeBreak
        case endBreak
        case reset
        case completeEarly
        case disable
        case undo
        case edit
        case delete
        
        var id: String { rawValue }
    }
    
    struct ActionItem: Identifiable {
        let id: ActionID
        let title: String
        let systemImage: String
        let isDestructive: Bool
    }
    
    // MARK: - Action Items
    
    var actionItems: [ActionItem] {
        var items: [ActionItem] = [
            actionItem(.viewInsights),
            actionItem(.reflections)
        ]
        if !hasBuddyLink || ownershipResolved {
            if isViewerOwner {
                items.append(actionItem(.buddyUp))
            } else if canLeaveBuddy {
                items.append(actionItem(.leaveBuddy))
            }
        }
        
        if !isFutureDay {
            if isCompleted || isSkipped {
                items.append(actionItem(.undo))
            } else if isPastUncompleted {
                items.append(actionItem(.complete))
                items.append(actionItem(.disable))
            } else if isPaused {
                items.append(actionItem(.endBreak))
                items.append(actionItem(isScheduleHabit ? .completeEarly : .reset))
            } else if isScheduleOrTimerActive {
                items.append(actionItem(.takeBreak))
                items.append(actionItem(isScheduleHabit ? .completeEarly : .reset))
            } else if isScheduleOrTimerUpcoming {
                items.append(actionItem(.start, title: startActionTitle))
                items.append(actionItem(.disable))
            } else if kind == .track || isActive {
                items.append(actionItem(.complete))
                items.append(actionItem(.disable))
            } else {
                items.append(actionItem(.start, title: startActionTitle))
                items.append(actionItem(.disable))
            }
        }
        
        if canShowOwnerManagementActions {
            items.append(actionItem(.edit))
            items.append(actionItem(.delete))
        }
        return items
    }
    
    private func actionItem(_ id: ActionID, title overrideTitle: String? = nil) -> ActionItem {
        switch id {
        case .viewInsights:
            return ActionItem(
                id: id,
                title: "View Insights",
                systemImage: "info.circle",
                isDestructive: false
            )
        case .reflections:
            return ActionItem(
                id: id,
                title: "Reflections",
                systemImage: "book.pages.fill",
                isDestructive: false
            )
        case .buddyUp:
            return ActionItem(
                id: id,
                title: "Buddy up",
                systemImage: "person.2.badge.plus",
                isDestructive: false
            )
        case .leaveBuddy:
            return ActionItem(
                id: id,
                title: "Leave buddy",
                systemImage: "person.2.slash",
                isDestructive: true
            )
        case .start:
            return ActionItem(
                id: id,
                title: overrideTitle ?? startActionTitle,
                systemImage: "play.fill",
                isDestructive: false
            )
        case .complete:
            return ActionItem(
                id: id,
                title: "Complete",
                systemImage: "checkmark.circle.fill",
                isDestructive: false
            )
        case .takeBreak:
            return ActionItem(
                id: id,
                title: "Take a break",
                systemImage: "pause.fill",
                isDestructive: false
            )
        case .endBreak:
            return ActionItem(
                id: id,
                title: "End break",
                systemImage: "play.fill",
                isDestructive: false
            )
        case .reset:
            return ActionItem(
                id: id,
                title: "Reset",
                systemImage: "arrow.counterclockwise",
                isDestructive: false
            )
        case .completeEarly:
            return ActionItem(
                id: id,
                title: "Complete early",
                systemImage: "checkmark.circle",
                isDestructive: false
            )
        case .disable:
            return ActionItem(
                id: id,
                title: "Disable for a while",
                systemImage: "pause.circle",
                isDestructive: false
            )
        case .undo:
            return ActionItem(
                id: id,
                title: "Undo",
                systemImage: "arrow.uturn.backward.circle",
                isDestructive: false
            )
        case .edit:
            return ActionItem(
                id: id,
                title: "Edit",
                systemImage: "pencil",
                isDestructive: false
            )
        case .delete:
            return ActionItem(
                id: id,
                title: "Delete",
                systemImage: "trash",
                isDestructive: true
            )
        }
    }

    private var viewerUserId: UUID? {
        habitFacade.account.auth.session?.userId
    }

    var isViewerOwner: Bool {
        guard let viewerUserId, let habitOwnerUserId else { return true }
        return viewerUserId == habitOwnerUserId
    }

    var canLeaveBuddy: Bool {
        guard ownershipResolved else { return false }
        guard !isViewerOwner else { return false }
        return hasBuddyLink
    }

    var canShowOwnerManagementActions: Bool {
        isViewerOwner && (!hasBuddyLink || ownershipResolved)
    }

    var isSharedHabit: Bool {
        hasBuddyLink
    }

    private var hasBuddyLink: Bool {
        let friends = currentInstance?.friends ?? initialData?.instance?.friends ?? []
        return hasBuddyLinkState || !friends.isEmpty
    }

    private var ownershipResolved: Bool {
        habitOwnerUserId != nil
    }
}
