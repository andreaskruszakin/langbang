import SwiftUI

// MARK: - Models

private struct PaywallFAQItem: Identifiable {
    let id = UUID()
    let question: String
    let answer: AttributedString
}

private func faqAnswer(_ markdown: String) -> AttributedString {
    (try? AttributedString(markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(markdown)
}

// MARK: - FAQ Section

struct AuthPaywallFAQSection: View {
    private let items: [PaywallFAQItem] = [
        .init(
            question: "How is Tunnelvision different from other app blockers?",
            answer: faqAnswer("Most app blockers only hide apps. Tunnelvision turns limits into **real boundaries** — set daily app limits, get shielded when time runs out, and ask a friend to approve extra time only when you truly need it.\n\nYou also build the habits that replace the scrolling — tracked daily, with streaks that keep you going.")
        ),
        .init(
            question: "Why would I pay for Tunnelvision if Apple’s Screen Time is free?",
            answer: faqAnswer("Apple’s Screen Time tells you how much time you spent. It doesn’t stop you from breaking your own rules.\n\nFor most of us struggling with phone addiction, **it won’t be enough**.\n\n**Tunnelvision is built on top of Screen Time** and adds what’s missing: friend-approved unlocks so you stay accountable, focus schedules that hold you to your own rules, unlimited habits and Visions to replace scrolling with real progress, and a shield that actually blocks you when the limit hits.")
        ),
        .init(
            question: "What does “friend-approved unlocks” mean?",
            answer: faqAnswer("When you hit a limit and need more time, you send a short unlock request to a friend. They can see the habit you’re working on, and decide whether to approve a temporary unlock.\n\n**Limits stay accountable instead of optional** — because one tap from you could just disable them, but one tap from a friend feels very different.")
        ),
        .init(
            question: "I can’t stick to screen time restrictions — how will Tunnelvision help?",
            answer: faqAnswer("With Tunnelvision, you’ll build **small, long-term habits** instead of unsustainable restrictions.\n\nDaily limits, focus schedules, and friend-approved unlocks work together so when motivation dips, the system still holds. Phone detoxes don’t work. Tunnelvision does.")
        ),
        .init(
            question: "Does Tunnelvision work on my other devices?",
            answer: faqAnswer("Tunnelvision is available on iOS. You can use it on both iPhone and iPad with the same account.")
        ),
        .init(
            question: "Can I trust you with my screen time data?",
            answer: faqAnswer("Yes. Tunnelvision is built on top of Apple’s Screen Time framework. Your blocking permissions stay on-device, and your app activity data doesn’t leave your phone.")
        ),
        .init(
            question: "Can I cancel my subscription easily?",
            answer: faqAnswer("Yes. You can cancel anytime from your Apple ID subscription settings. If you cancel before your trial or billing period ends, you won’t be charged for the next renewal.")
        )
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("FAQ")
                .font(.title.weight(.bold))
                .foregroundStyle(.white)

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    AuthPaywallFAQRow(
                        item: item,
                        showsDivider: index < items.count - 1,
                        isInitiallyExpanded: index == 0
                    )
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(red: 0.1, green: 0.1, blue: 0.11))
            )
        }
    }
}

// MARK: - FAQ Row

private struct AuthPaywallFAQRow: View {
    let item: PaywallFAQItem
    let showsDivider: Bool

    @State private var isExpanded: Bool

    init(item: PaywallFAQItem, showsDivider: Bool, isInitiallyExpanded: Bool = false) {
        self.item = item
        self.showsDivider = showsDivider
        _isExpanded = State(initialValue: isInitiallyExpanded)
    }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.28)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    Text(item.question)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.white.opacity(0.72))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Text(item.answer)
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.82))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .transition(.opacity)
            }

            if showsDivider {
                Divider()
                    .overlay(Color.white.opacity(0.08))
            }
        }
        .clipped()
        .animation(.easeInOut(duration: 0.28), value: isExpanded)
    }
}
