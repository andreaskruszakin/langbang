import SwiftUI
import FamilyControls

/// Card that reflects the current Screen Time selection and routes to the picker.
struct VisionAppsCard: View {
    @Binding var selection: FamilyActivitySelection
    var onEdit: () -> Void

    private var appCount: Int {
        selection.applicationTokens.count + selection.categoryTokens.count
    }

    private var domainCount: Int {
        selection.webDomainTokens.count
    }

    private var hasSelection: Bool {
        appCount > 0 || domainCount > 0
    }

    var body: some View {
        Button(action: onEdit) {
            cardContent
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var cardContent: some View {
        if hasSelection {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Selected Apps")
                        .font(.system(.title3, weight: .semibold))
                        .foregroundStyle(.white)
                    HStack(spacing: 14) {
                        HStack(spacing: 6) {
                            Image(systemName: "apps.iphone")
                            Text("\(appCount)")
                        }
                        HStack(spacing: 6) {
                            Image(systemName: "globe")
                            Text("\(domainCount)")
                        }
                    }
                    .font(.system(.callout, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                }

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Text("Edit")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(.white)
            }
        } else {
            HStack(spacing: 16) {
                Image(systemName: "apps.iphone")
                    .font(.system(size: 24))
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Select Apps")
                        .font(.system(.title3, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
    }
}

#Preview {
    struct PreviewWrapper: View {
        @State private var selection = FamilyActivitySelection()
        var body: some View {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 20) {
                    VisionAppsCard(selection: $selection, onEdit: {})
                    VisionAppsCard(selection: .constant(FamilyActivitySelection()), onEdit: {})
                }
                .padding()
            }
        }
    }

    return PreviewWrapper().preferredColorScheme(.dark)
}
