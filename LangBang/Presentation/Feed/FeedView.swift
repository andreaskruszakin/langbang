import SwiftUI

/// The vertical feed: one sentence per page, swipe up for the next.
struct FeedView: View {
    @Environment(AppModel.self) private var app
    @Bindable var model: FeedViewModel
    @State private var showTopics = false

    var body: some View {
        ZStack(alignment: .top) {
            LBColor.ink.ignoresSafeArea()
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(model.items) { item in
                        ClipPage(model: model, item: item, isActive: item.id == model.activeID,
                                 onTopic: { showTopics = true })
                            .containerRelativeFrame([.horizontal, .vertical])
                            .id(item.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $model.activeID)
            .scrollIndicators(.hidden)
            .ignoresSafeArea()
            .onChange(of: model.activeID) { old, new in model.activeChanged(from: old, to: new) }

            FeedTopBar(onTopics: { showTopics = true })
            ToastView()
            CelebrationStamp()
        }
        .heatFlash(trigger: app.caught)
        // Topics change here or in Settings; either way the queue starts over.
        .onChange(of: app.topics) { _, _ in model.rebuild() }
        .sheet(item: cardSheet, onDismiss: { model.cardDismissed() }) { selection in
            switch app.options.cardVariant {
            case .sentenceFirst: WordCardSentenceFirst(selection: selection, model: model)
            case .answerFirst: WordCardAnswerFirst(selection: selection, model: model)
            default: WordCardView(selection: selection, model: model)
            }
        }
        .overlay {
            if app.options.cardVariant == .onVideo, let card = model.card {
                WordCardOnVideo(selection: card, model: model).id(card.id)
            }
        }
        .sheet(isPresented: $showTopics) {
            TopicPickerView { topics in
                app.setTopics(topics)
                showTopics = false
            }
            .presentationBackground(LBColor.ink)
        }
    }
}

extension FeedView {
    /// The open card as a sheet, except in variant C, which draws its own card over the clip.
    private var cardSheet: Binding<CardSelection?> {
        app.options.cardVariant == .onVideo ? .constant(nil) : $model.card
    }
}

/// Topic chip left; today's clips and Caught on the right.
private struct FeedTopBar: View {
    @Environment(AppModel.self) private var app
    let onTopics: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onTopics) {
                HStack(spacing: 6) {
                    Text(topicTitle)
                        .font(.system(size: 15, weight: .semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(LBColor.text)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .glassEffect(cornerRadius: 18, tint: .black.opacity(0.25), isInteractive: true)
            }
            .buttonStyle(PressStyle())
            .fixedSize()
            .accessibilityLabel("Topics: \(topicTitle)")
            .accessibilityIdentifier("topic-chip")

            Spacer(minLength: 0)
            TodayRing()
            HStack(spacing: 5) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 15, weight: .semibold))
                Text("\(app.caught)")
                    .font(.system(size: 17, weight: .bold))
                    .contentTransition(.numericText())
                    .monospacedDigit()
            }
            .foregroundStyle(LBColor.text)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .glassEffect(cornerRadius: 18, tint: .black.opacity(0.25))
            .bangBurst(trigger: app.caught, pieces: 10, reach: 64)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Caught \(app.caught)")
            .accessibilityIdentifier("caught-count")
        }
        .padding(.horizontal, DSSpacing.screenPadding)
        .padding(.top, 4)
    }

    private var topicTitle: String {
        app.topics.compactMap { app.library.topic($0)?.name }.joined(separator: " + ")
    }
}

/// "Caught one." pops in over the feed when a returning word passes without a tap.
private struct ToastView: View {
    @Environment(AppModel.self) private var app
    @State private var shown: String?

    var body: some View {
        ZStack {
            if let shown {
                ConfirmBadge(title: shown, icon: "checkmark.seal.fill")
                    .transition(.asymmetric(insertion: .scale(scale: 0.9).combined(with: .opacity),
                                            removal: .opacity))
                    .accessibilityIdentifier("caught-toast")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .onChange(of: app.toast) { _, toast in
            guard let toast else { return }
            withAnimation(LBMotion.pop) { shown = toast }
            Haptics.caught()
            app.toast = nil
            Task {
                try? await Task.sleep(for: .seconds(1.6))
                withAnimation(LBMotion.leave) { shown = nil }
            }
        }
    }
}
