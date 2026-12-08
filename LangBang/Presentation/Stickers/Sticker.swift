import SwiftUI

/// One award drawn as a die-cut vinyl sticker: its own silhouette, a thick white border, a slight
/// tilt, glossy red with a white glyph or white paper with a red seal, and a shine band that
/// `shine` sweeps across (0 before, 1 after). All of it is shapes and type, so it stays sharp at
/// any size. `locked` draws the same silhouette as a dashed gray outline for the shelf.
struct Sticker: View, Animatable {
    let award: Award
    var count: Int?
    var size: CGFloat = 150
    var locked = false
    var shine: CGFloat = 1

    /// Animating `shine` redraws the band at every step instead of jumping from start to end.
    var animatableData: CGFloat {
        get { shine }
        set { shine = newValue }
    }

    var body: some View {
        let art = StickerArt(award: award, count: count)
        let shape = art.shape
        // Andreas's tuning from the picker (08-12-2026): a 5pt edge on a 150pt sticker, gloss 0.8.
        let border = size * 0.034
        ZStack {
            if locked {
                shape
                    .stroke(LBColor.textMuted.opacity(0.7),
                            style: StrokeStyle(lineWidth: max(1.5, size * 0.022), lineJoin: .round, dash: [size * 0.05, size * 0.04]))
            } else {
                // The die-cut edge: the shape stroked wide in white behind its own fill.
                shape
                    .stroke(Color.white, style: StrokeStyle(lineWidth: border * 2, lineJoin: .round))
                    .shadow(color: LBColor.oxblood.opacity(0.55), radius: size * 0.03, y: size * 0.025)
                shape.fill(art.paper ? Color(red: 0.99, green: 0.97, blue: 0.95) : LBColor.accent)
                // Vinyl: light from the top, a printed rim where the ink meets the white, the shine.
                shape.fill(LinearGradient(colors: [.white.opacity(art.paper ? 0 : 0.18), .clear, .black.opacity(art.paper ? 0 : 0.1)],
                                          startPoint: .top, endPoint: .bottom))
                shape.stroke(Color.black.opacity(art.paper ? 0.06 : 0.14), lineWidth: max(1, size * 0.012))
                Color.clear
                    .overlay {
                        Rectangle()
                            .fill(LinearGradient(colors: [.clear, .white.opacity(0.44), .clear], startPoint: .leading, endPoint: .trailing))
                            .frame(width: size * 0.28, height: size * 2)
                            .rotationEffect(.degrees(24))
                            .offset(x: -size + shine * size * 2)
                            .opacity(shine > 0 && shine < 1 ? 1 : 0)
                    }
                    .clipShape(shape)
                glyph(art)
                if art.eyelet {
                    Circle()
                        .fill(LBColor.oxblood)
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: size * 0.025))
                        .frame(width: size * 0.12, height: size * 0.12)
                        .offset(y: -size * 0.36)
                }
            }
        }
        .frame(width: size * art.aspect, height: size)
        .rotationEffect(.degrees(locked ? 0 : art.tilt))
        .accessibilityHidden(true)
    }

    private func glyph(_ art: StickerArt) -> some View {
        let ink = art.paper ? LBColor.accent : Color.white
        return VStack(spacing: 0) {
            switch art.mark {
            case .text(let text):
                Text(text)
                    .font(.system(size: size * art.markScale, weight: .black))
                    .tracking(-size * 0.01)
            case .symbol(let name):
                Image(systemName: name)
                    .font(.system(size: size * art.markScale, weight: .black))
            case .none:
                EmptyView()
            }
            if let sub = art.sub {
                Text(sub)
                    .font(.system(size: size * 0.13, weight: .heavy))
            }
        }
        .foregroundStyle(ink)
        // A hairline of offset ink under the mark, like a print that sits a touch off register.
        .shadow(color: art.paper ? LBColor.accent.opacity(0.18) : LBColor.oxblood.opacity(0.35), radius: 0, y: size * 0.012)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .padding(size * 0.14)
        .overlay {
            if art.stampRing {
                Circle()
                    .strokeBorder(ink, lineWidth: size * 0.035)
                    .frame(width: size * 0.66, height: size * 0.66)
            }
        }
        .offset(y: art.glyphOffset * size)
    }
}

/// The design of each award: its silhouette and its mark. Marks are numbers, the ¡! bang and drawn
/// symbols, never words in one language, because LangBang teaches more than Japanese.
private struct StickerArt {
    enum Mark {
        case text(String)
        case symbol(String)
        /// The shape is the mark.
        case none
    }

    let shape: AnyShape
    let mark: Mark
    var sub: String?
    var markScale: CGFloat = 0.36
    /// White paper with a red mark instead of red vinyl.
    var paper = false
    /// A round rubber-stamp ring around the mark, on paper.
    var stampRing = false
    /// Small, and different per sticker, so a full shelf looks stuck on by hand.
    var tilt: Double = 1
    /// Width over height.
    var aspect: CGFloat = 1
    var glyphOffset: CGFloat = 0
    /// A punched eyelet near the top, for the tag.
    var eyelet = false

    init(award: Award, count: Int?) {
        switch award {
        case .fiveInARow:
            shape = AnyShape(Burst(points: 12, depth: 0.2))
            mark = .text("¡\(count ?? 5)!")
        case .tenInARow:
            shape = AnyShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            mark = .text("¡\(count ?? 10)!")
            markScale = 0.4
            tilt = -2
            aspect = 1.15
        case .twentyFiveInARow:
            shape = AnyShape(Burst(points: 16, depth: 0.16))
            mark = .text("¡\(count ?? 25)!")
            markScale = 0.32
            tilt = 2
        case .dailyGoal:
            shape = AnyShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            mark = .symbol("flag.checkered")
            markScale = 0.5
            paper = true
            tilt = -1
        case .firstSave:
            shape = AnyShape(BangPair())
            mark = .none
            tilt = 3
            aspect = 0.62
        case .firstCatch:
            shape = AnyShape(Circle())
            mark = .symbol("checkmark")
            markScale = 0.3
            paper = true
            stampRing = true
            tilt = -2
        case .threeDays:
            shape = AnyShape(Tag())
            mark = .text("3")
            sub = "days"
            markScale = 0.4
            tilt = 2
            aspect = 0.72
            glyphOffset = 0.08
            eyelet = true
        case .sevenDays:
            shape = AnyShape(Burst(points: 7, depth: 0.3))
            mark = .text("7")
            markScale = 0.38
            tilt = -3
            glyphOffset = 0.02
        case .firstWords:
            shape = AnyShape(SpeechBubble())
            mark = .symbol("waveform")
            markScale = 0.3
            tilt = 1
            aspect = 1.1
            glyphOffset = -0.07
        }
    }
}

/// A star of `points` tips with rounded joins, the bang burst.
private struct Burst: Shape {
    let points: Int
    let depth: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        for i in 0..<(points * 2) {
            let angle = Double(i) / Double(points * 2) * 2 * .pi - .pi / 2
            let radius = i.isMultiple(of: 2) ? r : r * (1 - depth)
            let point = CGPoint(x: centre.x + cos(angle) * radius, y: centre.y + sin(angle) * radius)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// The icon's two bangs, ¡ and !, side by side and touching, one sitting low and one high, cut
/// as one piece.
private struct BangPair: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let bar = w * 0.5
        let round = CGSize(width: bar / 2, height: bar / 2)
        let drop = h * 0.08
        let gap = bar * 0.16
        let tall = h - drop - bar - gap
        let parts = [
            // ¡ on the left: dot up top, bar below, sitting low.
            Path(ellipseIn: CGRect(x: rect.minX, y: rect.minY + drop, width: bar, height: bar)),
            Path(roundedRect: CGRect(x: rect.minX, y: rect.minY + drop + bar + gap, width: bar, height: tall), cornerSize: round),
            // ! on the right: bar up top, dot below, sitting high.
            Path(roundedRect: CGRect(x: rect.maxX - bar, y: rect.minY, width: bar, height: tall), cornerSize: round),
            Path(ellipseIn: CGRect(x: rect.maxX - bar, y: rect.minY + tall + gap, width: bar, height: bar)),
        ]
        return parts.dropFirst().reduce(parts[0]) { $0.union($1) }
    }
}

/// A luggage tag: a tall card with clipped top corners. `Sticker` adds the eyelet.
private struct Tag: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, cut = w * 0.3, r = w * 0.1
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + cut, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - r), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cut))
        path.closeSubpath()
        return path
    }
}

/// A rounded speech bubble with its tail at the lower left.
private struct SpeechBubble: Shape {
    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.78)
        let bubble = Path(roundedRect: body, cornerRadius: body.height * 0.4, style: .continuous)
        var tail = Path()
        tail.move(to: CGPoint(x: rect.minX + rect.width * 0.2, y: body.maxY - 2))
        tail.addLine(to: CGPoint(x: rect.minX + rect.width * 0.14, y: rect.maxY))
        tail.addLine(to: CGPoint(x: rect.minX + rect.width * 0.44, y: body.maxY - 2))
        tail.closeSubpath()
        return bubble.union(tail)
    }
}
