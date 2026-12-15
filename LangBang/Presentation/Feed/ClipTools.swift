import SwiftUI

/// The panel grows from the dots. Its bottom edge stays put while Report replaces the controls.
struct ClipTools: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var still
    let model: FeedViewModel
    let clip: Clip
    @State private var shown = false
    @State private var reporting = false
    @State private var reported = false

    private static let reasons = ["Wrong subtitle", "Wrong translation", "Wrong video", "Something else"]

    var body: some View {
        ZStack(alignment: .bottom) {
            Button(action: dismiss) {
                RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous)
                    .fill(.black.opacity(0.16))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close clip tools")
            .accessibilityIdentifier("dismiss-tools")

            VStack(spacing: 8) {
                if reporting { report } else { options }
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(LBColor.text)
            .buttonStyle(PressStyle())
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(LBColor.sheet, in: LBFeed.panelShape)
            .overlay { LBFeed.panelShape.strokeBorder(.white.opacity(0.12), lineWidth: 0.5) }
            .scaleEffect(still || shown ? 1 : 0.96, anchor: UnitPoint(x: 0.86, y: 1))
            .offset(y: still || shown ? 0 : 6)
            .padding(LBFeed.panelInset)
        }
        .opacity(shown ? 1 : 0)
        .onAppear { withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.22)) { shown = true } }
        .accessibilityAction(.escape) { if reporting && !reported { reporting = false } else { dismiss() } }
    }

    private func dismiss() {
        withAnimation(.easeOut(duration: 0.14)) { model.toolsOpen = false }
    }

    @ViewBuilder private var options: some View {
        Toggle(isOn: Binding(get: { app.handsFree }, set: { enabled in
            model.setHandsFree(enabled)
            Haptics.tap()
            dismiss()
        })) {
            HStack(spacing: 10) {
                LBIcon.auto.image(20)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hands-free").fontWeight(.semibold)
                    Text(app.handsFree ? "Next clip after two plays" : "Repeat this clip")
                        .font(.system(size: 13))
                        .foregroundStyle(LBColor.text.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .toggleStyle(HandsFreeSwitch())
        .frame(minHeight: 46)
        .padding(.horizontal, 6)
        .accessibilityIdentifier("more-hands-free")

        if let page = model.activePage {
            let slow = model.player(for: page)?.isSlow == true
            HStack(spacing: 8) {
                Button {
                    model.replay(page)
                    dismiss()
                } label: {
                    action(.replay, "Replay").studyControl(RoundedRectangle(cornerRadius: 13))
                }
                .accessibilityIdentifier("rail-replay")
                Button {
                    model.slow(page)
                    dismiss()
                } label: {
                    action(.slow, slow ? "0.75×" : "Slower")
                        .studyControl(RoundedRectangle(cornerRadius: 13), selected: slow)
                }
                .accessibilityLabel(slow ? "Return to normal speed" : "Play at 0.75 speed")
                .accessibilityAddTraits(slow ? .isSelected : [])
                .accessibilityIdentifier("rail-slow")
            }
        }

        HStack(spacing: 4) {
            Text("Subtitles").padding(.leading, 6)
            Spacer(minLength: 2)
            ForEach(SubtitleMode.allCases, id: \.self) { mode in
                let picked = model.subtitleMode == mode
                Button {
                    model.setSubtitles(mode)
                    dismiss()
                } label: {
                    Text(mode.short)
                        .font(.system(size: 14, weight: .medium))
                        .frame(minWidth: 44, maxWidth: 56, minHeight: 44)
                        .studyControl(RoundedRectangle(cornerRadius: 11), selected: picked)
                }
                .accessibilityLabel(mode.label)
                .accessibilityAddTraits(picked ? .isSelected : [])
                .accessibilityIdentifier("more-subtitles-\(mode.rawValue)")
            }
        }
        .padding(.vertical, 4)

        let liked = app.isBanger(clip.id)
        HStack(spacing: 8) {
            Button {
                model.toggleLike(clip)
                dismiss()
            } label: {
                action(.banger, liked ? "Liked" : "Like")
            }
            .accessibilityLabel(liked ? "Unlike clip" : "Like clip")
            .accessibilityAddTraits(liked ? .isSelected : [])
            .accessibilityIdentifier("banger")
            ShareLink(item: model.shareText(clip)) { action(.share, "Share") }
                .simultaneousGesture(TapGesture().onEnded { model.logShare(clip) })
                .accessibilityIdentifier("rail-share")
            Button { reporting = true } label: { action(.report, "Report") }
                .accessibilityIdentifier("more-report")
        }
        .foregroundStyle(LBColor.text.opacity(0.82))
    }

    private func action(_ icon: LBIcon, _ title: String) -> some View {
        HStack(spacing: 7) {
            if icon == .banger && app.isBanger(clip.id) {
                icon.image(18)
                    .foregroundStyle(.white)
                    .padding(3)
                    .refractedMark(phase: 0.46, scale: 18.0 / 62)
                    .frame(width: 18, height: 18)
            } else {
                icon.image(18)
            }
            Text(title)
        }
        .frame(maxWidth: .infinity, minHeight: 46)
        .contentShape(Rectangle())
    }

    private var report: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(reported ? "Saved on this phone." : "What's wrong with this clip?")
                .font(.system(size: 17, weight: .semibold))
                .padding(6)
                .accessibilityIdentifier("report-title")
            if !reported {
                ForEach(Self.reasons, id: \.self) { reason in
                    Button {
                        guard !reported else { return }
                        app.report(clip.id, reason: reason)
                        Haptics.tap()
                        reported = true
                    } label: {
                        Text(reason)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.horizontal, 14)
                            .studyControl(RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityIdentifier("report-\(reason)")
                }
            }
            Button {
                if reported { dismiss() } else { reporting = false }
            } label: {
                Text(reported ? "Done" : "Back")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("report-back")
        }
    }
}

extension SubtitleMode {
    /// The short labels fit alongside the Subtitles title.
    var short: String {
        switch self {
        case .all: "All"
        case .japanese: "JP"
        case .off: "Off"
        }
    }
}

private struct HandsFreeSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack {
                configuration.label
                Spacer(minLength: 4)
                Capsule()
                    .fill(configuration.isOn ? LBColor.primary : LBColor.textMuted.opacity(0.45))
                    .frame(width: 44, height: 26)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(configuration.isOn ? LBColor.ink : LBColor.text)
                            .frame(width: 20, height: 20)
                            .padding(3)
                    }
            }
            .frame(minHeight: 46)
            .contentShape(Rectangle())
        }
        .accessibilityRepresentation {
            Toggle("Hands-free", isOn: configuration.$isOn).toggleStyle(.switch)
        }
    }
}
