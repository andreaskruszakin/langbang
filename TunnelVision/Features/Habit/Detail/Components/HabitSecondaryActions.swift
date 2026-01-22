import SwiftUI

struct HabitSecondaryAction: Identifiable {
    let id: String
    let title: String
    let action: () -> Void
    
    init(id: String? = nil, title: String, action: @escaping () -> Void) {
        self.id = id ?? title
        self.title = title
        self.action = action
    }
}

struct HabitSecondaryActions: View {
    let actions: [HabitSecondaryAction]
    
    var body: some View {
        VStack(spacing: 12) {
            ForEach(actions) { action in
                Button(action: action.action) {
                    Text(action.title)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(Color.white.opacity(0.4))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    HabitSecondaryActions(actions: [
        HabitSecondaryAction(title: "Disable for a while", action: {}),
        HabitSecondaryAction(title: "Complete early", action: {})
    ])
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
