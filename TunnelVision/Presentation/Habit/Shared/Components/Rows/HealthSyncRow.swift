import SwiftUI

struct HealthSyncRow: View {
    var body: some View { row("Health Sync", value: "No") }

    private func row(_ title: String, value: String) -> some View {
        VStack(spacing: 0) {
            HStack { Text(title).font(.system(.title3)); Spacer(); HStack(spacing: 4) { Text(value).font(.system(.callout)).foregroundStyle(.gray); Image(systemName: "chevron.right").foregroundStyle(.gray) } }
                .padding(.vertical, 16)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Color.clear.glassTint())
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}


