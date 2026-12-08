import AVFoundation
import SwiftUI

/// The welcome: a real person talking fills the screen, and over them a tilted cloud of chips says
/// "delicious" in every language LangBang plans to teach. The chips keep flipping over like cards to
/// another language, and the one green chip always names the language the person on screen speaks.
struct WelcomeStep: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false
    @State private var talk = TalkingHead()
    /// Catalogue index shown by each chip, row by row.
    @State private var slots: [[Int]] = (0..<6).map { row in (0..<6).map { (row * 4 + $0 + 1) % Language.catalogue.count } }

    /// The chip that follows the speaker: third row, fourth chip, which lands near the middle of the screen.
    private static let litSlot = (row: 2, column: 3)
    private static let flipEvery: Duration = .milliseconds(420)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("LANGBANG")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(LBColor.text)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)

            // The cloud is wider than the screen; it sits in an overlay so it never widens the layout.
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay { cloud }
                .clipped()
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.55),
                                             .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .opacity(arrived ? 1 : 0)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 10) {
                Text("Learn any language by scrolling")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(LBColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Short clips of real people saying real sentences. Tap the one word you don't know, and it comes back later in a new clip.")
                    .font(.system(size: 16))
                    .foregroundStyle(LBColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .background { speaker }
        .onAppear {
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.9)) { arrived = true }
            talk.start(still: reduceMotion)
        }
        .onDisappear { talk.stop() }
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.flipEvery)
                flipOne()
            }
        }
    }

    private var cloud: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(slots.indices, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(slots[row].indices, id: \.self) { column in
                        let lit = (row, column) == Self.litSlot
                        let language = lit ? talk.language : Language.catalogue[slots[row][column]]
                        ZStack {
                            WordChip(language: language, lit: lit)
                                .id(language.id)
                                .transition(.cardFlip)
                        }
                    }
                }
                .offset(x: CGFloat(row % 2 == 0 ? -60 : -150) + (arrived ? 0 : 40))
            }
        }
        .fixedSize()
        .rotationEffect(.degrees(-12))
        .animation(.spring(duration: 0.5, bounce: 0.2), value: slots)
        .animation(.spring(duration: 0.5, bounce: 0.2), value: talk.language)
    }

    /// The person talking, full bleed and dimmed, fading to black under the copy so it stays readable.
    private var speaker: some View {
        ZStack {
            LBColor.ink
            if talk.hasClips {
                PlayerLayerView(player: talk.player)
                    .opacity(talk.showing ? 0.62 : 0)
                    .animation(.easeOut(duration: 0.22), value: talk.showing)
            }
            LinearGradient(stops: [.init(color: LBColor.ink.opacity(0.35), location: 0),
                                   .init(color: LBColor.ink.opacity(0.1), location: 0.3),
                                   .init(color: LBColor.ink.opacity(0.85), location: 0.62),
                                   .init(color: LBColor.ink, location: 0.8)],
                           startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// Turns one chip over to a language none of its row neighbours shows.
    private func flipOne() {
        let row = Int.random(in: slots.indices)
        let column = Int.random(in: slots[row].indices)
        guard (row, column) != Self.litSlot else { return }
        let taken = Set(slots[row])
        let count = Language.catalogue.count
        let next = (1..<count).lazy.map { (slots[row][column] + $0 * 3) % count }.first { !taken.contains($0) }
        slots[row][column] = next ?? (slots[row][column] + 1) % count
    }
}

/// Plays the bundled talking clips one after another, muted, and says which language is on screen.
@Observable
private final class TalkingHead {
    let player = AVPlayer()
    private(set) var language = Language.catalogue[0]
    /// False for a moment between clips, so one face fades out before the next fades in.
    private(set) var showing = false
    private let clips = TalkClip.bundled
    private var index = 0
    private var endObserver: NSObjectProtocol?

    var hasClips: Bool { !clips.isEmpty }

    /// Starts the loop. With `still`, it shows the first clip's first frame and never moves on.
    func start(still: Bool) {
        guard hasClips, endObserver == nil else { return }
        player.isMuted = true
        player.actionAtItemEnd = .pause
        load(0, play: !still)
        guard !still else { return }
        endObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification,
                                                             object: nil, queue: .main) { [weak self] note in
            guard let self, (note.object as? AVPlayerItem) === self.player.currentItem else { return }
            MainActor.assumeIsolated { self.advance() }
        }
    }

    func stop() {
        player.pause()
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
    }

    private func advance() {
        showing = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            load((index + 1) % clips.count, play: true)
        }
    }

    private func load(_ next: Int, play: Bool) {
        index = next
        let clip = clips[next]
        guard let url = clip.url else { return }
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        language = Language.named(clip.language) ?? language
        showing = true
        if play { player.play() }
    }
}

private struct WordChip: View {
    let language: Language
    /// The one chip in the accent: the language the person on screen is speaking.
    var lit = false

    var body: some View {
        HStack(spacing: 6) {
            Text(language.sample)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(lit ? LBColor.onAccent : LBColor.text)
            Text(language.name)
                .font(.system(size: 12))
                .foregroundStyle(lit ? LBColor.onAccent.opacity(0.6) : LBColor.textMuted)
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(lit ? LBColor.accent : LBColor.card.opacity(0.82), in: Capsule())
        .overlay(Capsule().strokeBorder(LBColor.hairline))
        .fixedSize()
    }
}

/// A chip turning over on its horizontal axis: the old word tips away at the top while the new one
/// swings up from underneath, like a card on a flip board.
private struct CardFlip: ViewModifier {
    let angle: Double

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), anchor: .center, perspective: 0.5)
            .opacity(1 - min(abs(angle) / 90, 1))
    }
}

private extension AnyTransition {
    static var cardFlip: AnyTransition {
        .asymmetric(insertion: .modifier(active: CardFlip(angle: -90), identity: CardFlip(angle: 0)),
                    removal: .modifier(active: CardFlip(angle: 90), identity: CardFlip(angle: 0)))
    }
}
