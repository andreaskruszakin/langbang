import SwiftUI
import UIKit

private struct CommentsRoute: Identifiable, Hashable {
    let id = UUID()
    let entryId: String?
    let captureId: UUID?
    let postId: UUID?
}

private struct ShareRoute: Identifiable, Hashable {
    let id: String
}

struct HomeView: View {
    @ObservedObject private var vm: HomeViewModel
    @EnvironmentObject private var profileRouter: ProfileRoutingManager

    @State private var shareRoute: ShareRoute?
    @State private var isHabitSelectionPresented = false
    @State private var activeCommentsRoute: CommentsRoute?
    @State private var deletePanelConfirm: (entry: VisionFeedEntry, panel: HabitPanel)?
    
    private let onRequestOpenCamera: (() -> Void)?
    private let registerPostCreatedHandler: ((@escaping () async -> Void) -> Void)?

    init(
        viewModel: HomeViewModel,
        onRequestOpenCamera: (() -> Void)? = nil,
        registerPostCreatedHandler: ((@escaping () async -> Void) -> Void)? = nil
    ) {
        self._vm = ObservedObject(wrappedValue: viewModel)
        self.onRequestOpenCamera = onRequestOpenCamera
        self.registerPostCreatedHandler = registerPostCreatedHandler
    }

    private var shouldShowEmptyState: Bool {
        vm.entries.isEmpty && !vm.hasActiveVisions
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                DesignSystem.Colors.background.ignoresSafeArea()

                if shouldShowEmptyState {
                    GreetingCardView {
                        isHabitSelectionPresented = true
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .padding(.horizontal, 24)
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            HomeSegmentControl(
                                segment: $vm.segment,
                                onTakeProof: {
                                    onRequestOpenCamera?()
                                },
                                onMyFriends: {
                                    vm.segment = .feed
                                }
                            )
                            .padding(.horizontal, 16)

                            if vm.segment == .feed {
                                VStack(alignment: .leading, spacing: 0) {
                                    HStack(spacing: 16.0) {
                                        Image(systemName: "camera.badge.clock.fill")
                                            .font(.system(size: 22.0))
                                            .frame(width: 36.0, height: 30.0)
                                        Text("Capture your progress before the day ends.")
                                            .font(.system(.footnote))
                                            .foregroundStyle(.primary)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                        Group {
                                            if #available(iOS 26.0, *) {
                                                Button("Capture") { onRequestOpenCamera?() }
                                                    .font(.system(.footnote, weight: .semibold))
                                                    .buttonStyle(.glassProminent)
                                                    .controlSize(.large)
                                                    .buttonBorderShape(.roundedRectangle(radius: 12))
                                                    .tint(.white)
                                                    .foregroundStyle(.black)
                                            } else {
                                                Button(action: { onRequestOpenCamera?() }) {
                                                    Text("Capture").font(.system(.footnote, weight: .semibold))
                                                }
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 8)
                                                .background(Capsule().fill(Color.white))
                                                .foregroundStyle(.black)
                                            }
                                        }
                                    }
                                    .padding(12.0)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color(red: 0.1098, green: 0.1098, blue: 0.11839))
                                    .contentShape(RoundedRectangle(cornerRadius: 16.0, style: .circular))
                                    .clipShape(RoundedRectangle(cornerRadius: 16.0, style: .circular))
                                    .onTapGesture { onRequestOpenCamera?() }
                                }
                                .padding(.horizontal, 16)

                                LazyVStack(spacing: 24) {
                                    if vm.entries.isEmpty && vm.isRefreshing {
                                        ProgressView().padding()
                                    }
                                    ForEach(vm.entries, id: \.id) { entry in
                                        VisionPostRow(
                                            entry: entry,
                                            onOpenComments: {
                                                if let captureId = entry.captureId {
                                                    activeCommentsRoute = CommentsRoute(
                                                        entryId: entry.id,
                                                        captureId: captureId,
                                                        postId: entry.latestPostId
                                                    )
                                                } else if let pid = entry.latestPostId {
                                                    activeCommentsRoute = CommentsRoute(
                                                        entryId: nil,
                                                        captureId: nil,
                                                        postId: pid
                                                    )
                                                }
                                            },
                                            onShare: { shareRoute = ShareRoute(id: entry.id) },
                                            onProfileTap: { user in
                                                profileRouter.presentProfile(
                                                    userId: user.id,
                                                    prefill: PublicProfilePrefill(
                                                        username: user.username,
                                                        displayName: user.displayName,
                                                        avatarURL: user.avatarURL
                                                    )
                                                )
                                            },
                                            onBoost: { Task { await vm.boost(entry: entry) } },
                                            onToggleLike: { tappedEntry in Task { await vm.toggleLike(entry: tappedEntry) } },
                                            onDeletePanel: { panel in
                                                deletePanelConfirm = (entry, panel)
                                            }
                                        )
                                        .onAppear { if let pid = entry.latestPostId { vm.startLikesStream(entryId: entry.id, postId: pid) } }
                                        .onDisappear { vm.stopLikesStream(entryId: entry.id) }
                                        .task { await vm.loadMoreIfNeeded(currentId: entry.id) }
                                    }
                                }
                                .padding(.top, 8)

                                if vm.entries.isEmpty && vm.hasActiveVisions {
                                    QuietMomentCard()
                                        .padding(.horizontal, 16)
                                        .padding(.top, 16)
                                }
                            } else {
                                Color.clear
                                    .frame(height: 1)
                                    .onAppear {
                                        onRequestOpenCamera?()
                                    }
                            }

                            Spacer(minLength: DesignSystem.Spacing.xl)
                        }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("TUNNELVISION")
                        .font(.system(.headline, weight: .bold))
                        .foregroundColor(.white)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        NotificationsView()
                            .environmentObject(SupabaseManager.shared)
                    } label: {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundColor(.white)
                    }
                    .accessibilityLabel("Notifications")
                }
            }
        }
        .onAppear {
            vm.onAppear()
            registerPostCreatedHandler? { [weak vm] in
                guard let vm else { return }
                await vm.reloadFeed(force: true)
            }
            let appearance = UISegmentedControl.appearance()
            appearance.backgroundColor = UIColor.black
            appearance.selectedSegmentTintColor = UIColor(white: 1.0, alpha: 0.18)
        }
        .conditionalRefresh(!shouldShowEmptyState) {
            await vm.refresh()
        }
        .fullScreenCover(item: $activeCommentsRoute) { route in
            NavigationStack {
                commentsDestination(for: route)
                    .navigationBarBackButtonHidden(true)
            }
            .environmentObject(SupabaseManager.shared)
        }
        .sheet(item: $shareRoute, content: { share in
            let deepLink = URL(string: "tunnelvision://feed/\(share.id)") ?? URL(string: "https://tunnel.vision/feed/\(share.id)")!
            ShareSheet(items: [deepLink])
        })
        .sheet(isPresented: $isHabitSelectionPresented) {
            HabitSelectionView()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: shouldShowEmptyState) { _, newValue in
#if DEBUG
            print("[HomeView] emptyStateChanged=\(newValue)")
#endif
        }
        .alert("Delete Post", isPresented: .init(
            get: { deletePanelConfirm != nil },
            set: { if !$0 { deletePanelConfirm = nil } }
        )) {
            Button("Cancel", role: .cancel) { deletePanelConfirm = nil }
            Button("Delete", role: .destructive) {
                guard let confirm = deletePanelConfirm else { return }
                Task {
                    await vm.deletePost(entry: confirm.entry, panel: confirm.panel)
                    deletePanelConfirm = nil
                }
            }
        } message: {
            if let confirm = deletePanelConfirm {
                Text("Are you sure you want to delete this \(confirm.panel.habitName) post? This action cannot be undone.")
            }
        }
    }
}

#Preview {
    HomeView(viewModel: HomeViewModel.preview())
        .environmentObject(SupabaseManager.shared)
        .environmentObject(ProfileRoutingManager())
}

private extension HomeView {
    func entry(for id: String) -> VisionFeedEntry? {
        vm.entries.first { $0.id == id }
    }

    @ViewBuilder
    func commentsDestination(for route: CommentsRoute) -> some View {
        if let entryId = route.entryId, let entry = entry(for: entryId) {
            PostCommentsView(source: .feedEntry(entry))
        } else if let postId = route.postId {
            PostCommentsView(source: .postId(postId))
        } else {
            EmptyView()
        }
    }
}

private extension View {
    @ViewBuilder
    func conditionalRefresh(_ isEnabled: Bool, action: @escaping () async -> Void) -> some View {
        if isEnabled {
            self.refreshable { await action() }
        } else {
            self
        }
    }
}
