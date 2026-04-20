import SwiftUI
import FamilyControls
import ManagedSettings

struct LimitsSelectionPill: View {
    let selection: FamilyActivitySelection

    private var selectedCount: Int {
        selection.applicationTokens.count
            + selection.categoryTokens.count
            + selection.webDomainTokens.count       // websites count toward the total so the pill doesn't say "Select Apps"
    }

    private var singleApplicationToken: ApplicationToken? {
        guard selectedCount == 1, selection.applicationTokens.count == 1 else { return nil }
        return selection.applicationTokens.first
    }

    private var singleCategoryToken: ActivityCategoryToken? {
        guard selectedCount == 1, selection.categoryTokens.count == 1 else { return nil }
        return selection.categoryTokens.first
    }

    private var singleWebDomainToken: WebDomainToken? {
        guard selectedCount == 1, selection.webDomainTokens.count == 1 else { return nil }
        return selection.webDomainTokens.first
    }

    private var multiSelectionLabel: String {
        if selectedCount == 0 { return "Select Apps" }
        if selectedCount == 1 { return "1 app" }
        return "\(selectedCount) apps"
    }

    var body: some View {
        HStack(spacing: 8) {
            if let token = singleApplicationToken {
                Label(token)
                    .labelStyle(.iconOnly)
                    .frame(width: 24, height: 24)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                Label(token)
                    .labelStyle(.titleOnly)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            } else if let token = singleCategoryToken {
                Label(token)
                    .labelStyle(.iconOnly)
                    .frame(width: 24, height: 24)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                Label(token)
                    .labelStyle(.titleOnly)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            } else if let token = singleWebDomainToken {
                // Single-website pill: Safari compass glyph + the domain string via Label's titleOnly
                // style. We draw our own SF Symbol because WebDomainToken's Label renders a small
                // icon that doesn't match Apple's native "circled compass" treatment.
                Image(systemName: "safari.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)

                Label(token)
                    .labelStyle(.titleOnly)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Image(systemName: selectedCount > 1 ? "square.stack.3d.up.fill" : "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)

                Text(multiSelectionLabel)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
            }

            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.6))
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 40)
        .background(Color.white.opacity(0.08), in: Capsule())
        .overlay { Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1) }
    }
}
