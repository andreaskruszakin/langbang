import SwiftUI

/// The topic rows, shared by onboarding and the feed's "switch topics" sheet.
/// Up to two topics; picking a third drops the oldest pick.
struct TopicList: View {
    @Environment(AppModel.self) private var app
    @Binding var picked: [String]
    @State private var tick = 0

    var body: some View {
        VStack(spacing: 10) {
            ForEach(app.library.topics) { topic in
                let order = picked.firstIndex(of: topic.id)
                SelectRow(selected: order != nil, identifier: "topic-\(topic.id)", action: { toggle(topic.id) }) {
                    GlyphTile(glyph: topic.glyph)
                } label: {
                    Text(topic.name)
                } detail: {
                    Text(topic.kana).font(LBFont.japanese(14, weight: .regular))
                }
            }
        }
        .sensoryFeedback(.selection, trigger: tick) { _, _ in Haptics.isEnabled }
    }

    private func toggle(_ id: String) {
        tick += 1
        withAnimation(LBMotion.arrive) { picked = Self.toggling(id, in: picked) }
    }

    /// The pick rule both topic pickers share: a second tap drops a topic, and a third pick drops
    /// the oldest so there are never more than two.
    static func toggling(_ id: String, in picked: [String]) -> [String] {
        var picked = picked
        if let index = picked.firstIndex(of: id) {
            picked.remove(at: index)
        } else {
            if picked.count == 2 { picked.removeFirst() }
            picked.append(id)
        }
        return picked
    }
}

/// The feed's topic switcher, opened from the topic chip in the top bar or from Settings.
struct TopicPickerView: View {
    @Environment(AppModel.self) private var app
    let onDone: ([String]) -> Void
    @State private var picked: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StepHeading(title: "Switch topics", subtitle: "Pick one or two. The feed starts over with them.")
                .padding(.top, 32)
                .padding(.bottom, 24)
            TopicList(picked: $picked)
            Spacer(minLength: 24)
            Button("Show these") { onDone(picked) }
                .buttonStyle(PrimaryPillStyle())
                .disabled(picked.isEmpty)
                .accessibilityIdentifier("start")
                .padding(.bottom, 8)
        }
        .padding(.horizontal, DSSpacing.screenPadding + 4)
        .background(LBColor.ink.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .onAppear { picked = app.topics }
    }
}

/// A row you pick, styled like a TunnelVision habit row: a tile, a name with a line under it,
/// and a round control on the right that fills white when picked.
struct SelectRow<Tile: View, Label: View, Detail: View>: View {
    let selected: Bool
    var enabled = true
    var trailingNote: String? = nil
    let identifier: String
    let action: () -> Void
    @ViewBuilder let tile: Tile
    @ViewBuilder let label: Label
    @ViewBuilder let detail: Detail

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                tile
                VStack(alignment: .leading, spacing: 2) {
                    label
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                    detail
                        .font(.system(size: 14))
                        .foregroundStyle(LBColor.textMuted)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                if let trailingNote {
                    Text(trailingNote)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LBColor.textMuted)
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(Color.white.opacity(0.08), in: Capsule())
                } else {
                    PickMark(selected: selected)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 72)
            .background(selected ? LBColor.cardPressed : LBColor.card,
                        in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(selected ? Color.white.opacity(0.35) : LBColor.hairline))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .opacity(enabled ? 1 : 0.55)
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// The round control on a pickable row: a dashed ring with a plus, white with a check when picked.
struct PickMark: View {
    let selected: Bool
    /// Counts the times this mark was picked, so the small burst plays on a pick and not on an unpick.
    @State private var picks = 0

    var body: some View {
        ZStack {
            if selected {
                Circle().fill(LBColor.accent)
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(LBColor.onAccent)
                    .transition(.scale.combined(with: .opacity))
            } else {
                Circle().strokeBorder(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(LBColor.text)
            }
        }
        .frame(width: 30, height: 30)
        .bangBurst(trigger: picks, pieces: 8, reach: 38)
        .onChange(of: selected) { _, now in if now { picks += 1 } }
        .accessibilityHidden(true)
    }
}

/// A square tile holding a glyph or an SF Symbol at the start of a row.
struct GlyphTile: View {
    var glyph: String? = nil
    var symbol: String? = nil

    var body: some View {
        Group {
            if let glyph {
                Text(glyph).font(LBFont.japanese(22, weight: .bold)).minimumScaleFactor(0.5)
            } else if let symbol {
                Image(systemName: symbol).font(.system(size: 20, weight: .semibold))
            }
        }
        .foregroundStyle(LBColor.text)
        .frame(width: 48, height: 48)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// A step heading, as in TunnelVision's first run: the question, then one gray line under it.
struct StepHeading: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(LBColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 16))
                    .foregroundStyle(LBColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
