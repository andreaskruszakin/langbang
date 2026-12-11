import SwiftUI

/// The More sheet on a clip, on paper: hands-free, slower, subtitles, replay, share and report.
/// Everything the right rail used to hold, out of the way of the clip.
struct MoreSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let model: FeedViewModel
    let clip: Clip
    @State private var reporting = false
    @State private var reported = false

    private static let reasons = ["Wrong subtitle", "Wrong translation", "Bad bang", "Something else"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if reporting {
                report
            } else {
                options
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(LBColor.paperInk)
        .presentationDetents([.height(reporting ? 340 : 430)])
        .presentationBackground(LBColor.paper)
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
        .animation(LBMotion.arrive, value: reporting)
    }

    private var options: some View {
        VStack(spacing: 8) {
            Toggle(isOn: Binding(get: { app.handsFree }, set: { model.setHandsFree($0) })) {
                MoreLabel(icon: .auto, title: "Hands-free", detail: "Each bang plays twice, then the next one comes by itself")
            }
            .tint(LBColor.paperInk)
            .padding(.horizontal, 14)
            .frame(minHeight: 62)
            .background(LBColor.paperFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityIdentifier("more-hands-free")

            HStack(spacing: 8) {
                LBIcon.subtitles.image(20)
                Text("Subtitles")
                    .font(.system(size: 16, weight: .medium))
                Spacer(minLength: 0)
                HStack(spacing: 2) {
                    ForEach(SubtitleMode.allCases, id: \.self) { mode in
                        let picked = model.subtitleMode == mode
                        Button {
                            withAnimation(LBMotion.press) { model.setSubtitles(mode) }
                        } label: {
                            Text(mode.short)
                                .font(.system(size: 13, weight: picked ? .semibold : .medium))
                                .foregroundStyle(picked ? LBColor.paper : LBColor.paperMuted)
                                .padding(.horizontal, 10)
                                .frame(minWidth: 44, minHeight: 32)
                                .background(picked ? LBColor.paperInk : .clear,
                                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(mode.label)
                        .accessibilityAddTraits(picked ? .isSelected : [])
                        .accessibilityIdentifier("more-subtitles-\(mode.rawValue)")
                    }
                }
                .padding(3)
                .background(LBColor.paperFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 62)
            .background(LBColor.paperFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            HStack(spacing: 8) {
                MoreButton(icon: .replay, title: "Replay", id: "more-replay") {
                    if let page = model.activePage { model.replay(page) }
                    dismiss()
                }
                MoreButton(icon: .slow, title: "Slower", id: "more-slow",
                           active: model.activePage.flatMap { model.player(for: $0) }?.isSlow ?? false) {
                    if let page = model.activePage { model.slow(page) }
                    dismiss()
                }
                ShareLink(item: model.shareText(clip)) {
                    MoreButtonLabel(icon: .share, title: "Share")
                }
                .simultaneousGesture(TapGesture().onEnded { model.logShare(clip) })
                .accessibilityIdentifier("more-share")
                MoreButton(icon: .report, title: "Report", id: "more-report") { reporting = true }
            }
        }
    }

    private var report: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(reported ? "Thanks. That's in the log." : "What's wrong with this bang?")
                .font(.system(size: 20, weight: .semibold))
                .padding(.bottom, 6)
                .accessibilityIdentifier("report-title")
            ForEach(Self.reasons, id: \.self) { reason in
                Button {
                    guard !reported else { return }
                    app.report(clip.id, reason: reason)
                    withAnimation(LBMotion.pop) { reported = true }
                    Task {
                        try? await Task.sleep(for: .milliseconds(900))
                        dismiss()
                    }
                } label: {
                    Text(reason)
                        .font(.system(size: 16, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                        .padding(.horizontal, 16)
                        .background(LBColor.paperFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .disabled(reported)
                .accessibilityIdentifier("report-\(reason)")
            }
        }
    }
}

extension SubtitleMode {
    /// The segment's label in the More sheet and Settings.
    var short: String {
        switch self {
        case .all: "All"
        case .japanese: "JP"
        case .off: "Off"
        }
    }
}

private struct MoreLabel: View {
    let icon: LBIcon
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            icon.image(20)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .medium))
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(LBColor.paperMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct MoreButton: View {
    let icon: LBIcon
    let title: String
    let id: String
    var active = false
    let action: () -> Void
    @State private var presses = 0

    var body: some View {
        Button {
            presses += 1
            action()
        } label: {
            MoreButtonLabel(icon: icon, title: title, active: active, presses: presses)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

private struct MoreButtonLabel: View {
    let icon: LBIcon
    let title: String
    /// A control that is on fills with ink, the way the subtitle picker marks its choice.
    var active = false
    var presses = 0

    var body: some View {
        VStack(spacing: 6) {
            icon.image(22)
                .iconPress(icon, trigger: presses)
            Text(title)
                .font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(active ? LBColor.paper : LBColor.paperInk)
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(active ? LBColor.paperInk : LBColor.paperFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
