import SwiftUI

/// The sticker shelf in Your progress: every award in a row you scroll sideways. Earned ones in full
/// colour at their own tilt, locked ones as a dashed outline of the same shape with the name as
/// the hint. The one surface at rest that keeps red, because each red piece is already earned.
struct StickerShelf: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Your stickers")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                Spacer(minLength: 8)
                Text("\(app.awardsEarned) of \(Award.allCases.count)")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(LBColor.textMuted)
                    .monospacedDigit()
            }
            .padding(.horizontal, 18)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(Award.allCases) { award in
                        Slot(award: award, earnedAt: app.earnedAt(award))
                    }
                }
                .padding(.horizontal, 18)
                // Room for the tilted corners and the white edge's shadow.
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.vertical, 16)
        .background(LBColor.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LBColor.hairline))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sticker-shelf")
    }

    private struct Slot: View {
        let award: Award
        let earnedAt: Date?

        var body: some View {
            VStack(spacing: 10) {
                Sticker(award: award, size: 64, locked: earnedAt == nil)
                    .frame(width: 84, height: 76)
                Text(award.name)
                    .font(.system(size: 12, weight: earnedAt == nil ? .regular : .medium))
                    .foregroundStyle(earnedAt == nil ? LBColor.textMuted : LBColor.text)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(width: 84)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityIdentifier("shelf-\(award.rawValue)")
        }

        private var label: String {
            if let earnedAt {
                "\(award.name), earned \(earnedAt.formatted(date: .abbreviated, time: .omitted))"
            } else {
                "\(award.name), not earned yet: \(award.line())"
            }
        }
    }
}
