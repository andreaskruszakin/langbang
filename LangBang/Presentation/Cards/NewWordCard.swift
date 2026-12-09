import SwiftUI

/// The new-word card over the opening clip, drawn as a trading card: red frame, its number, its
/// kind, the clip frame where the word is said, the word with its reading and meaning, three facts,
/// its level and the "New word!" stamp. One sheen passes over it as it lands. A countdown hairline
/// runs across the top whatever hands-free says; at zero the next card comes or the clip starts. A
/// finger on the card holds the countdown until it lifts. The hear button says the word again and
/// restarts the countdown.
struct NewWordCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: FeedViewModel
    let wordID: String
    let clip: Clip
    @State private var shown = false
    @State private var sheen = false
    @State private var countdown: CGFloat = 0
    /// Bumped by the hear button, so the countdown starts over.
    @State private var round = 0
    @State private var hears = 0
    /// A finger is on the card: the countdown holds.
    @State private var held = false

    private var word: Word? { app.library.words[wordID] }
    private var tokenIndex: Int? { clip.tokenIndex(of: wordID) }
    private var token: Token? { tokenIndex.map { clip.tokens[$0] } }
    private var number: Int? { app.state.words[wordID]?.number }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.6)
                .ignoresSafeArea()
                .accessibilityHidden(true)
            if let word, let token {
                card(word, token)
                    .simultaneousGesture(DragGesture(minimumDistance: 0)
                        .onChanged { _ in held = true }
                        .onEnded { _ in held = false })
                    .padding(.top, 58)
                    .padding(.horizontal, 28)
                    .scaleEffect(shown || reduceMotion ? 1 : 0.92)
                    .offset(y: shown || reduceMotion ? 0 : 24)
                    .opacity(shown ? 1 : 0)
                VStack(spacing: 12) {
                    Text(number == 1 ? "Wow, your first word!" : "New word. Bang.")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(LBColor.accentText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Play the clip") { model.nextCard() }
                        .buttonStyle(PrimaryPillStyle())
                        .accessibilityIdentifier("play-clip")
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .opacity(shown ? 1 : 0)
            }
        }
        .onAppear {
            Haptics.bang()
            withAnimation(LBMotion.arrive) { shown = true }
            if !reduceMotion { withAnimation(LBMotion.sheen) { sheen = true } }
        }
        .task(id: round) { await runCountdown() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("new-word-card")
    }

    private func card(_ word: Word, _ token: Token) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(number.map { "No. \($0)" } ?? "")
                    .accessibilityIdentifier("card-number")
                Spacer(minLength: 8)
                Text(word.kind.capitalized)
                    .foregroundStyle(LBColor.paperInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(LBColor.paperMuted)
            .padding(.top, 4)
            .padding(.bottom, 8)

            ClipFrame(url: app.library.videoURL(for: clip), seconds: token.start + 0.05)
                .frame(height: 184)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    Button {
                        hears += 1
                        model.sayWord(wordID, in: clip)
                        round += 1
                    } label: {
                        LBIcon.hear.image(22)
                            .iconPress(.hear, trigger: hears)
                            .foregroundStyle(LBColor.paper)
                            .frame(width: 42, height: 42)
                            .background(LBColor.paperInk, in: Circle())
                    }
                    .buttonStyle(PressStyle())
                    .padding(8)
                    .accessibilityLabel("Hear it again")
                    .accessibilityIdentifier("hear-it")
                }

            Text(token.romaji ?? word.romaji)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(LBColor.paperMuted)
                .padding(.top, 10)
            Text(token.plain)
                .font(LBFont.japanese(58, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .accessibilityIdentifier("card-word")
            Text(token.gloss ?? word.shortMeaning)
                .font(.system(size: 24, weight: .semibold))
                .lineLimit(2)
                .padding(.top, 2)
            if let form = token.form {
                Text("\(form.label), \(form.rule)")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(LBColor.paperMuted)
                    .padding(.top, 4)
            }

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 7) {
                GridRow {
                    Text("Dictionary form").foregroundStyle(LBColor.paperMuted)
                    HStack(spacing: 6) {
                        Text(word.written).font(LBFont.japanese(14, weight: .bold))
                        if word.reading != word.written { Text(word.reading) }
                    }
                }
                GridRow {
                    Text("Means").foregroundStyle(LBColor.paperMuted)
                    Text(word.meanings.first ?? "").lineLimit(2)
                }
                GridRow {
                    Text("How common").foregroundStyle(LBColor.paperMuted)
                    Text(word.band.label)
                }
            }
            .font(.system(size: 14, weight: .medium))
            .padding(.top, 14)

            HStack {
                HStack(spacing: 8) {
                    Pips(level: 1, hot: true)
                    Text("Level 1 of \(StudyRules.topLevel)")
                }
                Spacer(minLength: 8)
                Text("New word!")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(LBColor.accentOnPaper)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(LBColor.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .rotationEffect(.degrees(-5))
            }
            .font(.system(size: 12.5, weight: .semibold))
            .padding(.top, 14)
        }
        .foregroundStyle(LBColor.paperInk)
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .background(LBColor.paper)
        .overlay(alignment: .top) { CountdownLine(progress: countdown, track: Color.black.opacity(0.1)) }
        .overlay { Sheen(passed: sheen).allowsHitTesting(false) }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(LBColor.accent, lineWidth: 5))
    }

    /// Fills the hairline over the countdown in tenths of a second, standing still while the card
    /// is held, then moves on.
    private func runCountdown() async {
        let tick = 0.1
        var elapsed = 0.0
        countdown = 0
        while elapsed < StudyRules.countdown {
            try? await Task.sleep(for: .seconds(tick))
            guard !Task.isCancelled else { return }
            if held { continue }
            elapsed += tick
            withAnimation(LBMotion.countdown(tick)) { countdown = min(1, elapsed / StudyRules.countdown) }
        }
        model.nextCard()
    }
}

/// A hairline that fills left to right as a countdown runs.
struct CountdownLine: View {
    let progress: CGFloat
    var track = Color.white.opacity(0.22)
    var fill = LBColor.accent
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(track)
                Rectangle().fill(fill).frame(width: proxy.size.width * progress)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// One shine across a card, left to right.
private struct Sheen: View {
    let passed: Bool

    var body: some View {
        GeometryReader { proxy in
            LinearGradient(stops: [.init(color: .clear, location: 0.36), .init(color: .white.opacity(0.8), location: 0.5),
                                   .init(color: .clear, location: 0.64)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .frame(width: proxy.size.width)
                .offset(x: passed ? proxy.size.width * 1.2 : -proxy.size.width * 1.2)
        }
        .accessibilityHidden(true)
    }
}

/// A word as a small collectible card: the clip frame, the word, its meaning and its level. A word
/// at the top level gets a foil edge, the newest word a red one. Used on the round end and in
/// Your words.
struct MiniWordCard: View {
    @Environment(AppModel.self) private var app
    let word: Word
    let level: Int
    let clipID: String?
    var isNew = false
    var hot = false
    var ground = LBColor.paper

    var body: some View {
        let clip = clipID.flatMap { app.library.clip($0) }
        let seconds = clip.flatMap { clip in clip.tokenIndex(of: word.id).map { clip.tokens[$0].start + 0.05 } } ?? 0.3
        VStack(alignment: .leading, spacing: 0) {
            ClipFrame(url: clip.flatMap { app.library.videoURL(for: $0) }, seconds: seconds)
                .frame(height: 62)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(word.written)
                .font(LBFont.japanese(16, weight: .bold))
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.top, 6)
                .padding(.horizontal, 3)
            Text(word.shortMeaning)
                .font(.system(size: 11.5))
                .foregroundStyle(LBColor.paperMuted)
                .lineLimit(1)
                .padding(.horizontal, 3)
            Pips(level: level, hot: hot)
                .padding(.top, 6)
                .padding(.horizontal, 3)
        }
        .foregroundStyle(LBColor.paperInk)
        .padding(.horizontal, 4)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(edge, lineWidth: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(word.written), \(word.shortMeaning), level \(level) of \(StudyRules.topLevel)")
    }

    private var edge: AnyShapeStyle {
        if isNew { return AnyShapeStyle(LBColor.accent) }
        if level >= StudyRules.topLevel {
            return AnyShapeStyle(LinearGradient(colors: [Color(white: 0.74), .white, Color(white: 0.61), Color(white: 0.96),
                                                         Color(white: 0.65)],
                                                startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        return AnyShapeStyle(LBColor.paperInk)
    }
}
