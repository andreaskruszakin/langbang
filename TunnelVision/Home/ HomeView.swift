import SwiftUI
import UIKit

private enum HomeRoute: Hashable { case publicProfile(UUID) }
private struct IdentUUID: Identifiable, Hashable { let id: UUID }

struct HomeView: View {
    @EnvironmentObject private var supabaseManager: SupabaseManager

    @StateObject private var vm = HomeViewModel(
        feedService: VisionFeedService(client: SupabaseManager.shared.client) { SupabaseManager.shared.currentUser?.id },
        postsService: SupabaseManager.shared.postsService,
        boostsService: BoostsService(client: SupabaseManager.shared.client) { SupabaseManager.shared.currentUser?.id }
    )

    @State private var navPath = NavigationPath()
    @State private var sheetUser: IdentUUID? = nil
    @State private var shareEntry: VisionFeedEntry? = nil
    @State private var isHabitSelectionPresented = false
    
    var onRequestOpenCamera: (() -> Void)? = nil

    private var shouldShowEmptyState: Bool {
        vm.entries.isEmpty && !vm.hasActiveVisions
    }
    
    var body: some View {
        NavigationStack(path: $navPath) {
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
                                            onOpenComments: { if let pid = entry.latestPostId { navPath.append(IdentUUID(id: pid)) } },
                                            onShare: { shareEntry = entry },
                                            onProfileTap: { _ in },
                                            onBoost: { Task { await vm.boost(entry: entry) } },
                                            onToggleLike: { postId in Task { await vm.toggleLike(postId: postId, for: entry.id) } }
                                        )
                                        .onAppear { if let pid = entry.latestPostId { vm.startLikesStream(entryId: entry.id, postId: pid) } }
                                        .onDisappear { vm.stopLikesStream(entryId: entry.id) }
                                        .task { await vm.loadMoreIfNeeded(currentId: entry.id) }
                                    }
                                }
                                .padding(.top, 8)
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
            let appearance = UISegmentedControl.appearance()
            appearance.backgroundColor = UIColor.black
            appearance.selectedSegmentTintColor = UIColor(white: 1.0, alpha: 0.18)
        }
        .conditionalRefresh(!shouldShowEmptyState) {
            await vm.refresh()
        }
        .navigationDestination(for: IdentUUID.self) { ident in
            PostCommentsView(source: .postId(ident.id))
                .environmentObject(SupabaseManager.shared)
        }
        .navigationDestination(for: HomeRoute.self) { route in
            switch route {
            case .publicProfile(let uid):
                PublicProfileView(userId: uid)
            }
        }
        .navigationDestination(for: UUID.self) { id in
            PostCommentsView(source: .postId(id))
                .environmentObject(SupabaseManager.shared)
        }
        .sheet(item: $shareEntry, content: { entry in
            let deepLink = URL(string: "tunnelvision://feed/\(entry.id)") ?? URL(string: "https://tunnel.vision/feed/\(entry.id)")!
            ShareSheet(items: [deepLink])
        })
        .sheet(isPresented: $isHabitSelectionPresented) {
            HabitSelectionView()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: shouldShowEmptyState) { newValue in
#if DEBUG
            print("[HomeView] emptyStateChanged=\(newValue)")
#endif
        }
    }
}

#Preview { HomeView().environmentObject(SupabaseManager.shared) }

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
