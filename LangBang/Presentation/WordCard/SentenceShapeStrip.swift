import SwiftUI

/// PLACEHOLDER (Andreas's idea): the sentence as coloured blocks, so the structure shows
/// (topic first, verb at the end). For learners whose problem is sentence structure rather than
/// vocabulary. LangBang's own approach to structure replaces it.
struct SentenceShapeStrip: View {
    let clip: Clip
    let highlight: Int

    private struct Block: Identifiable {
        let id: Int
        let role: SentenceRole
        let text: String
        let containsHighlight: Bool
    }

    private var blocks: [Block] {
        var blocks: [Block] = []
        for (index, token) in clip.tokens.enumerated() {
            guard let role = token.role else { continue }
            if let last = blocks.last, last.role == role {
                blocks[blocks.count - 1] = Block(id: last.id, role: role, text: last.text + token.plain,
                                                 containsHighlight: last.containsHighlight || index == highlight)
            } else {
                blocks.append(Block(id: index, role: role, text: token.plain, containsHighlight: index == highlight))
            }
        }
        return blocks
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Sentence shape")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LBColor.textMuted)
                Text("Placeholder")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(LBColor.textMuted)
                    .padding(.horizontal, 6)
                    .frame(height: 18)
                    .background(LBColor.sheetRow, in: Capsule())
            }
            FlowLayout(spacing: 4, lineSpacing: 4) {
                ForEach(blocks) { block in
                    let colors = LBColor.role(block.role)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(block.text)
                            .font(LBFont.japanese(15, weight: block.containsHighlight ? .bold : .medium))
                        Text(block.role.label)
                            .font(.system(size: 11, weight: .medium))
                            .opacity(0.8)
                    }
                    .foregroundStyle(colors.ink)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(colors.fill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("Japanese puts the verb last. Everything before it sets the scene.")
                .font(LBFont.caption)
                .foregroundStyle(LBColor.textMuted)
        }
    }
}
