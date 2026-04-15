import SwiftUI

// MARK: - Dashed Separator

struct AuthPaywallDashedSeparator: View {
    private let segmentCount = 26

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<segmentCount, id: \.self) { _ in
                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(maxWidth: .infinity)
                    .frame(height: 3)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
