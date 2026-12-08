import SwiftUI

/// Every saved word with its sentence, a replay of its clip and where it stands.
struct SavedView: View {
    @Environment(AppModel.self) private var app
    @State private var open: CardSelection?
    @State private var preview: ClipPlayer?
    @State private var showSources = false

    var body: some View {
        NavigationStack {
            ZStack {
                LBColor.ink.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        if app.saved.isEmpty && app.savedSentences.isEmpty {
                            empty
                        } else {
                            VStack(spacing: 10) {
                                ForEach(app.saved) { saved in
                                    if let clip = app.library.clip(saved.clipID),
                                       let word = app.library.words[saved.wordID],
                                       let index = clip.tokenIndex(of: saved.wordID) {
                                        SavedWordRow(saved: saved, word: word, clip: clip) {
                                            show(clip: clip, tokenIndex: index)
                                        }
                                    }
                                }
                            }
                            if !app.savedSentences.isEmpty { sentences }
                        }
                    }
                    .padding(.horizontal, DSSpacing.screenPadding)
                    .padding(.bottom, 110)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("Saved")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Sources") { showSources = true }
                        .font(.system(size: 15, weight: .medium))
                        .tint(LBColor.text)
                        .accessibilityIdentifier("sources")
                }
            }
            .navigationDestination(isPresented: $showSources) { SourcesView() }
        }
        .sheet(item: $open, onDismiss: { preview?.pause(); preview = nil }) { selection in
            WordCardView(selection: selection, model: nil, preview: preview)
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            Stat(value: app.caught, label: "Caught", accent: true)
            Rectangle().fill(LBColor.hairline).frame(width: 1, height: 56)
            Stat(value: app.saved.count, label: "Words")
            Rectangle().fill(LBColor.hairline).frame(width: 1, height: 56)
            Stat(value: app.savedSentences.count, label: "Lines")
        }
        .padding(.vertical, 18)
        .background(LBColor.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LBColor.hairline))
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Nothing saved yet.")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(LBColor.text)
            Text("Words you save come back later inside new clips. Spot one without help and it counts as caught.")
                .font(LBFont.body)
                .foregroundStyle(LBColor.textMuted)
            Button("Start watching") { app.tab = .watch }
                .buttonStyle(PrimaryPillStyle())
                .accessibilityIdentifier("go-watch")
                .padding(.top, 6)
        }
        .padding(.top, 20)
    }

    private var sentences: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Saved lines")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(LBColor.textMuted)
                .padding(.top, 10)
            ForEach(app.savedSentences) { saved in
                if let clip = app.library.clip(saved.clipID) {
                    Button {
                        show(clip: clip, tokenIndex: clip.tokenIndex(of: clip.newWord) ?? 0)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            FuriganaText(clip.tokens.map(\.text).joined(), size: 18, weight: .semibold,
                                         color: LBColor.text, rubyColor: LBColor.textMuted)
                            Text(clip.english)
                                .font(LBFont.body)
                                .foregroundStyle(LBColor.textMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(LBColor.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LBColor.hairline))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func show(clip: Clip, tokenIndex: Int) {
        preview?.pause()
        if let url = app.library.videoURL(for: clip) {
            let player = ClipPlayer(url: url, muted: app.options.muted)
            preview = player
            player.playSnippet(from: 0, to: clip.duration)
        }
        open = CardSelection(itemID: "saved-\(clip.id)", clip: clip, tokenIndex: tokenIndex)
    }
}

private struct Stat: View {
    let value: Int
    let label: String
    var accent = false

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(accent ? LBColor.accentText : LBColor.text)
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(accent ? LBColor.accentText : LBColor.text)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct SavedWordRow: View {
    let saved: SavedWord
    let word: Word
    let clip: Clip
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .lastTextBaseline, spacing: 10) {
                        FuriganaText(word.lemma, size: 26, weight: .bold, color: LBColor.text, rubyColor: LBColor.textMuted)
                        Text(word.meanings[0])
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(LBColor.textMuted)
                            .lineLimit(1)
                    }
                    Text(clip.plainSentence)
                        .font(LBFont.japanese(14, weight: .regular))
                        .foregroundStyle(LBColor.text.opacity(0.8))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 8) {
                    StatusChip(status: saved.status)
                    Image(systemName: "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(LBColor.textMuted)
                }
            }
            .padding(14)
            .background(LBColor.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LBColor.hairline))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("saved-\(word.id)")
    }
}

private struct StatusChip: View {
    let status: WordStatus

    var body: some View {
        Text(status.label)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(status == .caught ? LBColor.onAccent : LBColor.text)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(status == .caught ? LBColor.accent : (status == .comingBack ? Color.white.opacity(0.16) : Color.white.opacity(0.08)),
                        in: Capsule())
    }
}
