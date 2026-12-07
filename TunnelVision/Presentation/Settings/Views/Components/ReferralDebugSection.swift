#if DEBUG
import SwiftUI

struct ReferralDebugSection: View {
    @State private var vm: ReferralDebugViewModel

    init(userFacade: UserFacadeProtocol) {
        _vm = State(initialValue: ReferralDebugViewModel(referralService: userFacade.social.referral))
    }

    var body: some View {
        SettingsSection(title: "Referral QA") {
            VStack(spacing: 0) {
                debugRow(title: "Status", value: statusText)
                StyledDivider(.subtle, padding: 20)
                debugRow(title: "Referral Code", value: summary?.code ?? "—")
                StyledDivider(.subtle, padding: 20)
                debugRow(title: "Progress", value: progressText)
                StyledDivider(.subtle, padding: 20)
                debugRow(title: "Eligible", value: eligibleText)
                StyledDivider(.subtle, padding: 20)
                debugRow(title: "Offer Code", value: summary?.offerCode ?? "—")

                if let errorMessage = vm.errorMessage, !errorMessage.isEmpty {
                    StyledDivider(.subtle, padding: 20)
                    debugRow(title: "Error", value: errorMessage)
                }

                StyledDivider(.subtle, padding: 20)
                Button(action: { vm.load() }) {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Refresh")
                            .font(.system(.subheadline, weight: .semibold))
                        Spacer()
                    }
                    .foregroundStyle(.white)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                }
                .buttonStyle(.plain)
            }
        }
        .task { vm.load() }
    }

    private var summary: ReferralSummary? {
        vm.summary
    }

    private var statusText: String {
        if vm.isLoading {
            return "Loading…"
        }
        if vm.errorMessage != nil {
            return "Error"
        }
        return "Ready"
    }

    private var progressText: String {
        guard let summary else { return "—" }
        return "\(summary.count)/\(summary.goal)"
    }

    private var eligibleText: String {
        guard let summary else { return "—" }
        return summary.isEligible ? "Yes" : "No"
    }

    @ViewBuilder
    private func debugRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(.gray)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
    }
}
#endif
