import SwiftUI

struct HabitDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm: HabitDetailViewModel

    init(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date = Date()) {
        _vm = StateObject(wrappedValue: HabitDetailViewModel(habitId: habitId, kind: kind, date: date))
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        header
                        HabitProgressBar(progress: vm.progressFraction, startLabel: vm.windowStart, endLabel: vm.windowEnd)
                        divider
                        HabitPeersRow(peers: vm.peers)
                        HabitFeedGrid(posts: vm.posts) { _ in }
                        Spacer(minLength: 80)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                }
                .background(Color.black)

                HabitPrimaryActions(
                    kind: vm.kind,
                    isActive: vm.isActive,
                    onStart: { vm.start() },
                    onComplete: { vm.complete() },
                    onSecondary: { vm.secondaryAction() }
                )
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .onAppear { vm.onAppear() }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(vm.emoji) \(vm.title)")
                .font(.system(size: 44, weight: .bold))
            HStack(spacing: 6) {
                Image(systemName: "calendar")
                Text(vm.countdownText)
            }
            .foregroundStyle(.gray)
        }
    }

    private var divider: some View {
        ZStack {}
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 1.0, alignment: .top)
            .background(.quaternary)
            .padding(.top, 8)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) { Button { dismiss() } label: { Image(systemName: "chevron.backward") } }
        ToolbarItem(placement: .principal) { Text(vm.title).font(.headline) }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button(action: {}) { Image(systemName: "camera.fill") }
            Button(action: {}) { Text("Edit") }
        }
    }
}

#Preview {
    HabitDetailView(habitId: UUID(), kind: .schedule)
}


