import SwiftUI

/// Rounded menu for selecting an existing vision or starting a new one.
struct VisionPickerMenu: View {
    let factory: PresentationDependencyFactory
    @Binding var selectedVision: VisionGroup?
    var placeholderText: String = "Switch"
    var onSelectVision: ((VisionGroup) -> Void)?
    var canCreateNewVision: ((Int) -> Bool)?
    var onCreateNewVision: () -> Void
    var onShowPaywall: (() -> Void)?

    @State private var visions: [VisionGroup] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        Menu {
            menuContent
        } label: {
            labelContent
        }
        .menuStyle(.borderlessButton)
        .task {
            await loadVisionsIfNeeded()
        }
    }
}

// MARK: - Private Helpers
private extension VisionPickerMenu {
    @ViewBuilder
    var menuContent: some View {
        if isLoading {
            Label("Loading…", systemImage: "hourglass")
                .font(.system(.footnote, weight: .semibold))
        } else if let errorMessage {
            Button {
                Task { await reloadVisions() }
            } label: {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
            }
        } else if visions.isEmpty {
            Button(action: { handleNewVisionTap() }) {
                Label("New Vision", systemImage: "plus")
            }
        } else {
            ForEach(visions) { vision in
                Button {
                    selectedVision = vision
                    onSelectVision?(vision)
                } label: {
                    HStack(spacing: 10) {
                        Text("\(vision.emoji ?? "🌄") \(vision.name)")
                            .lineLimit(1)
                            .foregroundStyle(.white) // ensure visible in dark popover
                        Spacer()
                        if selectedVision?.id == vision.id {
                            Image(systemName: "checkmark")
                        }
                    }
                    .font(.body)
                }
            }

            Divider()

            Button(action: { handleNewVisionTap() }) {
                Label("New Vision", systemImage: "plus")
            }
        }
    }
    
    /// Handles "New Vision" tap with paywall gating.
    func handleNewVisionTap() {
        let currentCount = visions.count
        if canCreateNewVision?(currentCount) ?? true {
            onCreateNewVision()
        } else {
            onShowPaywall?()
        }
    }

    @ViewBuilder
    var labelContent: some View {
        HStack(spacing: 8) {
            Text(placeholderText)
                .font(.system(.body, weight: .semibold))
            Image(systemName: "chevron.down")
                .font(.system(size: 12, weight: .semibold))
        }
        .padding(.vertical, 0)
        .padding(.horizontal, 2)
        .foregroundStyle(.white)
        // Background removed as requested
        // .background(
        //     Capsule()
        //         .fill(Color.white.opacity(0.08))
        // )
        // .contentShape(Capsule())
    }

    func loadVisionsIfNeeded() async {
        guard visions.isEmpty else { return }
        await reloadVisions()
    }

    func reloadVisions() async {
        if isLoading { return }
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }

        do {
            // Ensure the per-user default "Better Me" group exists so it
            // always appears as an option in the picker.
            _ = try await factory.visions.visionService.ensureDefaultVisionGroup()
            let groups = try await factory.visions.visionService.listMine()
            let trimmed = deduplicate(groups)
            await MainActor.run {
                visions = trimmed
                #if DEBUG
                print("[VisionPickerMenu] Loaded \(trimmed.count) visions:")
                trimmed.forEach { v in
                    print("  • \(v.id) name='\(v.name)' emoji='\(v.emoji ?? "nil")'")
                }
                #endif
                if let selectedVision {
                    if let match = trimmed.first(where: { $0.id == selectedVision.id }) {
                        self.selectedVision = match
                    } else {
                        self.selectedVision = nil
                    }
                }
            }
        } catch {
            await MainActor.run {
                errorMessage = "Retry"
            }
        }

        await MainActor.run {
            isLoading = false
        }
    }

    func deduplicate(_ groups: [VisionGroup]) -> [VisionGroup] {
        var seen = Set<UUID>()
        var unique: [VisionGroup] = []
        unique.reserveCapacity(groups.count)
        for group in groups where seen.insert(group.id).inserted {
            unique.append(group)
        }
        return unique
    }
}

// MARK: - Preview
private struct VisionPickerMenuPreview: View {
    @State private var selected: VisionGroup?
    private let factory = MockAppContainer()

    var body: some View {
        VisionPickerMenu(
            factory: factory,
            selectedVision: $selected,
            placeholderText: "Switch",
            onSelectVision: { _ in },
            canCreateNewVision: { _ in true },
            onCreateNewVision: {}
        )
        .padding()
        .background(Color.black)
        .preferredColorScheme(.dark)
        .withAppContainer(factory)
    }
}

#Preview {
    VisionPickerMenuPreview()
}
