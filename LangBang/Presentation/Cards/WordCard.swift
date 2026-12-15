import SwiftUI
import UIKit

/// What one word's card shows, worked out once from the content and the learner's state, so the
/// large card, the small one and every moment that deals them agree.
struct CardContent: Equatable, Identifiable {
    var id: String { wordID }
    let wordID: String
    /// The word as it was said in its clip, else as the dictionary writes it.
    let written: String
    /// How it was said, in romaji.
    let reading: String
    let meaning: String
    /// The dictionary's spelling and its reading: "美味しい おいしい".
    let dictionaryForm: String
    /// The dictionary's first sense: "delicious, tasty".
    let means: String
    let kind: CardKind
    /// The drawing's asset name: the word's own when the content has one, else its kind's.
    let art: String
    var status: CardStatus
    var needsRefresh: Bool
    /// The order it was collected in. Nil for a word that started known.
    let number: Int?

    /// The kind's drawing doubles as the icon in the card's top row.
    var kindIcon: LBIcon {
        switch kind {
        case .food: .food
        case .place: .place
        case .thing: .thing
        case .feeling: .crush
        case .doing: .quick
        case .describing: .anime
        case .time: .session
        case .ending: .talk
        }
    }

    /// What VoiceOver reads for a card: the word, its meaning and where it stands.
    var spoken: String {
        "\(written), \(meaning). \(status.title) card. \(needsRefresh ? CardStatus.needsRefresh : status.earned)"
    }
}

extension AppModel {
    /// The card for a word, as the learner holds it now. `token` is the word as said in the clip the
    /// card came from; without one the card shows the dictionary's spelling.
    func card(for wordID: String, token: Token? = nil) -> CardContent? {
        guard let word = library.words[wordID] else { return nil }
        let record = state.words[wordID]
        let kind = CardKind(word: word)
        let own = word.art.map { "icon-\($0)" }
        let art = own.flatMap { UIImage(named: $0) == nil ? nil : $0 } ?? CardContent.kindArt(kind)
        let reading = word.reading == word.written ? word.written : "\(word.written) \(word.reading)"
        return CardContent(wordID: wordID, written: token?.plain ?? word.written, reading: token?.romaji ?? word.romaji,
                           meaning: word.cardMeaning(in: token), dictionaryForm: reading, means: word.meanings.first ?? "",
                           kind: kind, art: art, status: record?.status ?? .common,
                           needsRefresh: record?.needsRefresh ?? false, number: record?.number)
    }
}

extension CardContent {
    static func kindArt(_ kind: CardKind) -> String {
        "icon-" + {
            switch kind {
            case .food: "food"
            case .place: "place"
            case .thing: "thing"
            case .feeling: "crush"
            case .doing: "quick"
            case .describing: "anime"
            case .time: "session"
            case .ending: "talk"
            }
        }()
    }
}

/// A card's face, flat, at either size (CARDS.md, "The card"; art direction B). The finish, the
/// frame and the stamped drawing follow its status; `tilt` (-1...1 per axis) slides the foil and the
/// drawing's shine. The large face carries the countdown hairline and the hear button when the
/// moment gives it one.
struct WordCardFace: View {
    @Environment(\.cardFace) private var face
    let content: CardContent
    var size: LBCard.Size = .large
    var tilt: CGPoint = CardFinish.stillTilt
    /// 0...1 along the top edge, nil for no countdown.
    var countdown: CGFloat?
    var onHear: (() -> Void)?
    /// The newest status on the ladder pops in, for a card that just turned into it.
    var fresh = false
    @State private var hears = 0

    var body: some View {
        let status = content.status
        let shape = RoundedRectangle(cornerRadius: size.corner, style: .continuous)
        Group {
            if size == .large { large } else { small }
        }
        .foregroundStyle(ink.ink)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(status == .legendary ? LBColor.legendaryCard : face == .dark ? LBColor.cardDark : LBColor.cardPaper)
        .modifier(PaperFinish(status: status, tilt: tilt, on: face == .paper))
        .overlay { CardFrame(status: status, size: size, tilt: tilt, face: face) }
        .clipShape(shape)
        // Clipping only cuts the drawing: the stamped drawing's material is three times its size, and
        // without this a card in the grid caught taps meant for the filters above it.
        .contentShape(shape)
        // A small card reads as one element; a large one keeps its hear button reachable.
        .accessibilityElement(children: size == .small ? .ignore : .contain)
        .accessibilityLabel(content.spoken)
        .accessibilityIdentifier("card-\(content.wordID)")
        .accessibilityValue(status.title)
    }

    /// The card's inks for its status and the paper it is printed on.
    private var ink: CardInk { CardInk(status: content.status, face: face) }

    private var large: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                content.kindIcon.image(18)
                Text(content.kind.title)
                Spacer(minLength: 8)
                StatusChip(status: content.status, face: face)
            }
            .font(.system(size: LBCard.small, weight: .semibold))
            .frame(height: LBCard.topRow)

            // The row spans the card, so the hear button sits at the card's right edge, clear of the drawing.
            StampedDrawing(art: content.art, status: content.status, size: LBCard.Size.large.drawing, tilt: tilt, face: face)
                .frame(maxWidth: .infinity, minHeight: LBCard.drawingRow, maxHeight: LBCard.drawingRow, alignment: .leading)
                .padding(.leading, -4)
                .padding(.top, 10)
                .overlay(alignment: .trailing) { hearButton }

            Text(content.reading)
                .font(.system(size: LBCard.small))
                .foregroundStyle(ink.muted)
                .lineLimit(1)
                .padding(.top, 10)
            Text(content.written)
                .font(LBFont.japanese(LBCard.word, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(.leading, -2)
                .wordSpill(face == .dark)
                .accessibilityIdentifier("card-word")
            Group {
                if face == .dark {
                    Text(content.meaning).font(.system(size: 25, weight: .semibold)).minimumScaleFactor(0.7)
                } else {
                    Text(content.meaning).font(.system(size: LBCard.meaning, weight: .heavy)).tracking(-0.48)
                }
            }
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)

            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 4) {
                GridRow {
                    Text("Dictionary form").foregroundStyle(ink.muted)
                        .frame(width: LBCard.factLabel, alignment: .leading)
                    Text(content.dictionaryForm).lineLimit(1).minimumScaleFactor(0.7)
                }
                GridRow {
                    Text("Means").foregroundStyle(ink.muted)
                    Text(content.means).lineLimit(2)
                }
            }
            .font(.system(size: LBCard.small))
            .padding(.top, 12)
            .overlay(alignment: .top) { Rectangle().fill(ink.hairline).frame(height: 1) }
            .padding(.top, 12)

            Spacer(minLength: 8)

            HStack(spacing: 9) {
                StatusLadder(status: content.status, fresh: fresh)
                Text(content.needsRefresh && !fresh ? CardStatus.needsRefresh : content.status.earned)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("card-earned")
                Spacer(minLength: 4)
                if let number = content.number {
                    Text("No. \(number)")
                        .fontWeight(.regular)
                        .monospacedDigit()
                        .foregroundStyle(ink.muted)
                        .accessibilityIdentifier("card-number")
                }
            }
            .font(.system(size: LBCard.small, weight: .medium))
            .frame(height: 18)
        }
        .padding(.horizontal, LBCard.padding)
        .padding(.top, LBCard.padding)
        .padding(.bottom, 16)
        .overlay(alignment: .top) {
            if let countdown {
                CardCountdown(progress: countdown, ink: ink)
            }
        }
    }

    @ViewBuilder private var hearButton: some View {
        if let onHear {
            Button {
                hears += 1
                onHear()
            } label: {
                LBIcon.hear.image(20)
                    .iconPress(.hear, trigger: hears)
                    .frame(width: LBCard.hear, height: LBCard.hear)
                    .background(ink.fill, in: Circle())
            }
            .buttonStyle(PressStyle(scale: 0.9))
            .accessibilityLabel("Hear it again")
            .accessibilityIdentifier("hear-it")
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                content.kindIcon.image(14)
                Spacer(minLength: 0)
                LBIcon(status: content.status).image(14)
                    .foregroundStyle(content.status.accent(on: face))
            }
            StampedDrawing(art: content.art, status: content.status, size: LBCard.Size.small.drawing, tilt: tilt, face: face)
                .frame(height: 60, alignment: .leading)
                .padding(.leading, -4)
                .padding(.top, 5)
            Text(content.written)
                .font(LBFont.japanese(19, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.top, 6)
            Text(content.meaning)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ink.muted)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.top, 1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .bottomTrailing) {
            if content.needsRefresh {
                Circle().fill(LBColor.accent).frame(width: 8, height: 8).padding(.trailing, 7).padding(.bottom, 8)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// The feed's dark back catches light along the Bang mark. Paper cards keep the red back.
/// `charged` lights that line in the colour of the status the card is about to turn into.
struct WordCardBack: View {
    @Environment(\.cardFace) private var face
    var size: LBCard.Size = .large
    var charged: CardStatus?

    var body: some View {
        let inset: CGFloat = size == .large ? 8 : 5
        ZStack {
            if face == .dark { LBColor.cardDark } else { LBColor.accent }
            RoundedRectangle(cornerRadius: size.corner - inset, style: .continuous)
                .strokeBorder(charged?.charge ?? Color.white.opacity(0.4), lineWidth: charged == nil ? 1 : 2)
                .padding(inset)
            let height = size == .large ? LBCard.backMark : 44
            if face == .dark {
                BangMark(height: height, color: .white)
                    .bangLight(height: height)
            } else {
                BangMark(height: height, color: .white)
                    .shadow(color: Color(red: 0.43, green: 0, blue: 0.03).opacity(0.6), radius: 0, x: 1, y: 1.4)
                    .shadow(color: Color(red: 0.43, green: 0, blue: 0.03).opacity(0.28), radius: 2.5, y: 4)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: size.corner, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A card, face down")
        .accessibilityIdentifier("card-back")
    }
}

/// A card in the collection for a word not met yet: face down, in gray.
struct UnmetCard: View {
    var body: some View {
        let size = LBCard.Size.small
        ZStack {
            LBColor.cardUnmet
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(LBColor.paperInk.opacity(0.1), lineWidth: 1)
                .padding(6)
            BangMark(height: 44, color: LBColor.paperInk.opacity(0.2))
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: size.corner, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A word not met yet")
    }
}

/// The drawing, stamped into the card rather than printed on it: the icon is a mask over its
/// material, with a lit rim on its upper left, a small shadow on its lower right, and a narrow streak
/// of shine that slides with the tilt. Common is raised black ink; Rare, Epic and Legendary are red,
/// holo and gold foil.
struct StampedDrawing: View {
    let art: String
    let status: CardStatus
    let size: CGFloat
    let tilt: CGPoint
    var face: CardFace = .paper

    var body: some View {
        // On the dark card a Common drawing is stamped in light ink rather than black.
        let light = face == .dark && status == .common
        // The mock's material is a 115 degree gradient three times the drawing's size, slid by the tilt.
        let slide = CGSize(width: -tilt.x * LBCard.sway * 0.1 * size, height: tilt.y * LBCard.sway * 0.1 * size)
        LinearGradient(stops: light ? CardStatus.lightInk : status.material, startPoint: UnitPoint(x: -0.102, y: 0.219),
                       endPoint: UnitPoint(x: 1.102, y: 0.781))
            .frame(width: size * 3, height: size * 3)
            .offset(slide)
            .frame(width: size, height: size)
            .mask {
                Image(art).renderingMode(.template).resizable().scaledToFit()
            }
            .shadow(color: status.rim, radius: 0, x: -0.7, y: -0.8)
            .shadow(color: status == .legendary ? .black.opacity(0.85) : .black.opacity(0.32), radius: 0, x: 0.8, y: 1)
            .shadow(color: status == .legendary || light ? .black.opacity(0.6) : LBColor.paperInk.opacity(0.22),
                    radius: status == .legendary ? 2 : 1.5,
                    x: -tilt.x * LBCard.sway * 0.25, y: 3 + tilt.y * LBCard.sway * 0.2)
            .accessibilityHidden(true)
    }
}

/// The four status icons along a card's bottom, the earned ones solid, so a card shows what comes next.
struct StatusLadder: View {
    let status: CardStatus
    var fresh = false
    @Environment(\.cardsStill) private var reduceMotion
    @State private var popped = false

    var body: some View {
        HStack(spacing: 6) {
            ForEach(CardStatus.allCases, id: \.self) { step in
                LBIcon(status: step).image(16)
                    .opacity(step <= status ? 1 : (status == .legendary ? 0.32 : 0.2))
                    .scaleEffect(fresh && step == status && !popped && !reduceMotion ? 0 : 1)
            }
        }
        .accessibilityHidden(true)
        // A card can turn into its status while it is on screen, so the pop follows `fresh`, not the
        // ladder's first appearance.
        .onChange(of: fresh, initial: true) { _, new in
            guard new else { return }
            withAnimation(LBMotion.cardArrive) { popped = true }
        }
    }
}

/// The status, with its icon, in a chip on the card's top right.
private struct StatusChip: View {
    let status: CardStatus
    let face: CardFace

    var body: some View {
        HStack(spacing: 5) {
            LBIcon(status: status).image(14)
            Text(status.title).font(.system(size: 13, weight: .semibold))
        }
        .foregroundStyle(status.accent(on: face))
        .padding(.leading, 7)
        .padding(.trailing, 10)
        .frame(height: LBCard.topRow)
        .background(face == .dark && status != .epic ? Color.white.opacity(0.1) : status.chip, in: Capsule())
        .accessibilityIdentifier("card-status")
    }
}

/// The hairline along the top of a new card that fills as its countdown runs.
private struct CardCountdown: View {
    let progress: CGFloat
    let ink: CardInk

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(ink.hairline)
                Capsule().fill(ink.face == .dark ? LBColor.primary : ink.ink.opacity(0.75)).frame(width: proxy.size.width * progress)
            }
        }
        .frame(height: LBCard.countdownHeight)
        .padding(.horizontal, LBCard.countdownInset)
        .padding(.top, LBCard.countdownTop)
        .accessibilityHidden(true)
    }
}

/// The card's frame, drawn inside its edge: ink on Common, red on Rare, a rainbow on Epic that turns
/// a little with the tilt, and on Legendary gold with a gold hairline inside it.
private struct CardFrame: View {
    let status: CardStatus
    let size: LBCard.Size
    let tilt: CGPoint
    var face: CardFace = .paper

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size.corner, style: .continuous)
        switch status {
        case .common:
            if face == .dark {
                shape.strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
            } else {
                shape.strokeBorder(LBColor.paperInk, lineWidth: size.frame)
            }
        case .rare:
            shape.strokeBorder(face == .dark ? .white.opacity(0.32) : LBColor.accent, lineWidth: face == .dark ? 1 : size.frame)
        case .epic:
            shape.strokeBorder(AngularGradient(colors: LBColor.epicFrame, center: .center,
                                               angle: .degrees(210 + tilt.x * LBCard.sway * 0.5 * 5 - 90)),
                               lineWidth: size.epicFrame)
        case .legendary:
            ZStack {
                shape.strokeBorder(LBColor.gold, lineWidth: size.frame)
                if size == .large {
                    RoundedRectangle(cornerRadius: size.corner - 6, style: .continuous)
                        .strokeBorder(LBColor.gold.opacity(0.7), lineWidth: 0.75)
                        .padding(6)
                }
            }
        }
    }
}

extension LBIcon {
    /// A status's icon: token, gem, star, crown.
    init(status: CardStatus) {
        switch status {
        case .common: self = .st1
        case .rare: self = .st2
        case .epic: self = .st3
        case .legendary: self = .st4
        }
    }
}

/// A card's inks, from its status and the paper it is printed on: its text, its labels' second
/// gray, its hairlines and the hear button's fill. Legendary's black card and the feed's dark card
/// share the light inks.
struct CardInk {
    let status: CardStatus
    let face: CardFace

    private var light: Bool { status == .legendary || face == .dark }
    var ink: Color { light ? .white : LBColor.paperInk }
    var muted: Color {
        status == .legendary ? LBColor.legendaryMuted : face == .dark ? .white.opacity(0.55) : LBColor.cardMuted
    }
    var hairline: Color { light ? Color.white.opacity(face == .dark ? 0.1 : 0.22) : LBColor.paperInk.opacity(0.1) }
    var fill: Color { light ? Color.white.opacity(face == .dark ? 0.1 : 0.14) : LBColor.paperInk.opacity(0.06) }
}

extension EnvironmentValues {
    /// The paper word cards are printed on: the feed sets `.dark`, everywhere else stays `.paper`.
    @Entry var cardFace: CardFace = .paper
}

extension View {
    /// The word's spill on the dark card: the bottom of the glyphs stretched down in soft red and
    /// blue streaks (`Spill.metal`). The paper card keeps its plain word.
    @ViewBuilder func wordSpill(_ on: Bool) -> some View {
        if on { spill(length: LBCard.spill) } else { self }
    }
}

/// The paper's shader finish, on paper cards only: the dark card has no paper grain.
private struct PaperFinish: ViewModifier {
    let status: CardStatus
    let tilt: CGPoint
    let on: Bool

    func body(content: Content) -> some View {
        if on || status != .common { content.cardFinish(status, tilt: tilt) } else { content }
    }
}

extension CardStatus {
    /// The status chip's colour on either paper.
    func accent(on face: CardFace) -> Color { face == .dark && self == .common ? .white : accent }

    /// A Common drawing on the dark card: light ink with its narrow streak of shine.
    static let lightInk: [Gradient.Stop] = [
        .init(color: Color(white: 0.78), location: 0), .init(color: Color(white: 0.9), location: 0.435),
        .init(color: .white, location: 0.47), .init(color: Color(white: 0.9), location: 0.505),
        .init(color: Color(white: 0.74), location: 1),
    ]

    /// The status chip's colour and fill.
    var accent: Color {
        switch self {
        case .common: LBColor.paperInk
        case .rare: LBColor.accent
        case .epic: LBColor.epic
        case .legendary: .white
        }
    }

    var chip: Color {
        switch self {
        case .common: LBColor.paperInk.opacity(0.06)
        case .rare: LBColor.accent.opacity(0.1)
        case .epic: LBColor.epicChip
        case .legendary: Color.white.opacity(0.14)
        }
    }

    /// The line lit on a card's back while it charges up into this status.
    var charge: Color {
        switch self {
        case .common: LBColor.paperInk
        case .rare: LBColor.accent
        case .epic: Color(red: 0.561, green: 0.482, blue: 1.0)
        case .legendary: LBColor.goldLight
        }
    }

    /// The light on the drawing's upper left rim.
    var rim: Color {
        self == .legendary ? Color(red: 1, green: 0.965, blue: 0.812).opacity(0.95) : Color.white.opacity(0.9)
    }

    /// The drawing's material: raised black ink, red foil, holo foil, gold foil.
    var material: [Gradient.Stop] {
        func hex(_ value: UInt32) -> Color {
            Color(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
        }
        let stops: [(UInt32, Double)] = switch self {
        case .common: [(0x070707, 0), (0x131313, 0.435), (0x555555, 0.47), (0x131313, 0.505), (0x070707, 1)]
        case .rare: [(0xA30914, 0), (0xE60F1F, 0.28), (0xFF8F94, 0.46), (0xE60F1F, 0.58), (0xB00A16, 0.8), (0xE60F1F, 1)]
        case .epic: [(0x7B5CFF, 0), (0x19A8E8, 0.2), (0x18B878, 0.4), (0xE8A400, 0.6), (0xFF4F87, 0.8), (0x7B5CFF, 1)]
        case .legendary: [(0x9A7420, 0), (0xF3CF63, 0.26), (0xFFF6CF, 0.44), (0xD9B03C, 0.6), (0x9A7420, 0.8), (0xF3CF63, 1)]
        }
        return stops.map { Gradient.Stop(color: hex($0.0), location: $0.1) }
    }
}

extension View {
    /// A small card drawn at its own size and scaled to fill a space of another width, such as a grid
    /// cell on the smallest iPhone.
    func fitted(_ scale: CGFloat) -> some View {
        let small = LBCard.Size.small
        return scaleEffect(scale).frame(width: small.width * scale, height: small.height * scale)
    }
}
