import SwiftUI

struct LimitsView: View {
    @Environment(DeepLinkManager.self) private var deepLinkManager
    @State private var vm: LimitsViewModel
    @State private var selectedRequest: UnlockRequest?
    @State private var showEditLimits = false
    @State private var showSendRequest = false
    private let factory: PresentationDependencyFactory?

    init(viewModel: LimitsViewModel, factory: PresentationDependencyFactory? = nil) {
        _vm = State(initialValue: viewModel)
        self.factory = factory
    }

    var body: some View {
        ZStack {
            if vm.isLoading && vm.incomingRequests.isEmpty && vm.outgoingRequests.isEmpty {
                ProgressView()
                    .tint(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: DSSpacing.sectionSpacing) {
                        if let error = vm.error {
                            errorBanner(error)
                        }
                        incomingSection
                        outgoingSection
                    }
                    .padding(.horizontal, DSSpacing.screenPadding)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
        }
        .navigationTitle("Requests")
        .navigationBarTitleDisplayMode(.large)
        .toolbar { toolbarContent }
        .navigationDestination(isPresented: $showEditLimits) {
            EditLimitsView(viewModel: vm, factory: factory)
        }
        .navigationDestination(item: $selectedRequest) { request in
            RequestDetailView(request: request, viewModel: vm)
        }
        .sheet(isPresented: $showSendRequest, onDismiss: {
            deepLinkManager.clearUnlockRequestComposerRoute()
            Task { @MainActor in
                await vm.reassertBlockingState()
            }
        }) {
            if let factory {
                SendUnlockRequestSheet(
                    viewModel: vm,
                    factory: factory,
                    route: deepLinkManager.activeUnlockRequestComposerRoute
                )
            }
        }
        .onChange(of: deepLinkManager.activeUnlockRequestComposerRoute, initial: true) { _, route in
            guard route != nil else { return }
            Task { @MainActor in
                await vm.reassertBlockingState()
            }
            showSendRequest = true
        }
        .onChange(of: deepLinkManager.activeUnlockRequestDetailRoute, initial: true) { _, route in
            guard let route else { return }
            Task { @MainActor in
                await vm.loadData()
                selectedRequest = vm.request(id: route.requestId)
                deepLinkManager.clearUnlockRequestDetailRoute()
            }
        }
        .task { await vm.loadData() }
        .refreshable { await vm.loadData() }
        .onReceive(NotificationCenter.default.publisher(for: .limitsDataDidChange)) { _ in
            vm.refresh()
        }
        .background(alignment: .top) {
            LimitsTopFluidLight()
        }
        .appBackground()
    }

    // MARK: - Error Banner

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)

            Text(message)
                .font(DSTypography.bodySmall)
                .foregroundStyle(DSColors.textSecondary)
                .lineLimit(2)

            Spacer()

            Button("Retry") { vm.refresh() }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(CardTokens.padding)
        .glassCard()
    }

    // MARK: - Sections

    @ViewBuilder
    private var incomingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Incoming")
                .font(DSTypography.headline)
                .foregroundStyle(DSColors.textPrimary)

            if vm.incomingRequests.isEmpty {
                RequestsEmptyCard(message: "No Incoming Requests")
            } else {
                ForEach(vm.incomingRequests) { request in
                    RequestCard(request: request) {
                        selectedRequest = request
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var outgoingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Outgoing")
                    .font(DSTypography.headline)
                    .foregroundStyle(DSColors.textPrimary)

                Spacer()

                if factory != nil {
                    Button {
                        showSendRequest = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .bold))
                            Text("Request")
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                    }
                }
            }

            if vm.outgoingRequests.isEmpty {
                RequestsEmptyCard(message: "No Outgoing Time Requests")
            } else {
                ForEach(vm.outgoingRequests) { request in
                    RequestCard(request: request) {
                        selectedRequest = request
                    }
                }
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showEditLimits = true
            } label: {
                Text("Edit Limits")
                    .font(.subheadline.weight(.semibold))
            }
        }
    }
}

// MARK: - Previews

#Preview("Limits - With Requests") {
    let factory = MockAppContainer()
    NavigationStack {
        LimitsView(viewModel: .preview(), factory: factory)
    }
    .environment(DeepLinkManager())
    .environment(factory.avatarStore)
    .environment(factory.imageCache as? ImageCache ?? ImageCache())
    .preferredColorScheme(.dark)
}

#Preview("Limits - Empty") {
    let factory = MockAppContainer()
    NavigationStack {
        LimitsView(viewModel: .preview(), factory: factory)
    }
    .environment(DeepLinkManager())
    .environment(factory.avatarStore)
    .environment(factory.imageCache as? ImageCache ?? ImageCache())
    .preferredColorScheme(.dark)
}
