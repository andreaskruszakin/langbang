import SwiftUI

struct HomeSegmentControl: View {
    @Binding var segment: HomeSegment
    var onTakeProof: (() -> Void)? = nil
    var onMyFriends: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 32) {
            tab(title: "Take Proof", isSelected: segment == .proof) {
                if let onTakeProof { onTakeProof() } else { segment = .proof }
            }
            tab(title: "My Friends", isSelected: segment == .feed) {
                if let onMyFriends { onMyFriends() } else { segment = .feed }
            }
        }
        .contentShape(Rectangle())
        .animation(.easeInOut(duration: 0.2), value: segment)
    }

    private func tab(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(isSelected ? Color.white : Color.gray)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    StatefulPreviewWrapper(HomeSegment.proof) { binding in
        ZStack { Color.black.ignoresSafeArea() }
            .overlay(HomeSegmentControl(segment: binding).padding())
            .preferredColorScheme(.dark)
    }
}

// Helper for preview bindings
struct StatefulPreviewWrapper<Value, Content: View>: View {
    @State var value: Value
    var content: (Binding<Value>) -> Content
    init(_ initialValue: Value, content: @escaping (Binding<Value>) -> Content) {
        _value = State(initialValue: initialValue)
        self.content = content
    }
    var body: some View { content($value) }
}


