import SwiftUI

private struct ScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct VisionIdentityView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPreset: String? = nil
    var onAddOwn: (() -> Void)? = nil

    private let chipBackground = Color(red: 0.14618, green: 0.14662, blue: 0.15795)
    @State private var showTopBlur: Bool = false
    @State private var initialGlobalY: CGFloat? = nil
    @State private var navigateAddOwn: Bool = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 32.0) {
                        // Track scroll offset for top bar appearance
                        GeometryReader { geo in
                            Color.clear
                                .preference(key: ScrollOffsetPreferenceKey.self,
                                            value: geo.frame(in: .global).minY)
                        }
                        .frame(height: 1)
                        // Title + subtitle
                        VStack(spacing: 16.0) {
                            Text("What are you focused on? 🌱")
                                .font(.system(.title, weight: .semibold))
                                .multilineTextAlignment(.center)
                                .foregroundColor(.white)
                            Text("Goals, habits, or vibes you’re chasing… Pick from the list or add your own.")
                                .font(.system(.body))
                                .multilineTextAlignment(.center)
                                .foregroundColor(.gray)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)

                        // Sections
                        VStack(alignment: .leading, spacing: 16.0) {
                            section(title: "Fitness & Health", rows: [
                                ["🏃 Run", "🏋️ Gym", "🧘 Stretch"],
                                ["🚶 Walk", "🚿 Cold shower"],
                                ["🥗 Eat clean", "🛌 Sleep early"]
                            ])

                            section(title: "Mind & Focus", rows: [
                                ["📚 Read", "🧘 Meditate", "📓 Journal"],
                                ["🎯 Focus"]
                            ])

                            section(title: "Content & Creation", rows: [
                                ["🎥 Film", "📷 Post", "🎬 Edit"],
                                ["🧪 Create", "🎨 Design"]
                            ])

                            section(title: "Faith & Spiritual", rows: [
                                ["🙏 Pray", "📖 Bible", "✝️ Church"]
                            ])

                            section(title: "Learn & Work", rows: [
                                ["💻 Code", "🧠 Study", "✍️ Write"],
                                ["🧪 Build"]
                            ])

                            section(title: "Social & Personal", rows: [
                                ["☕ Talk", "🤝 Meet someone"],
                                ["👀 Compliment"]
                            ])

                            section(title: "Personal Growth", rows: [
                                ["🔒 Lock in", "🧘 Monk mode"],
                                ["💡 Brain dump", "✅ Finish task"]
                            ])
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 200.0)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16.0)
                    .padding(.top, 8.0)
                }
                .coordinateSpace(name: "vision_scroll")
                .onPreferenceChange(ScrollOffsetPreferenceKey.self) { _ in }

                // Top gradient overlay for nav bar area
                GeometryReader { gp in
                    LinearGradient(colors: [Color.black.opacity(1), Color.black.opacity(0)],
                                    startPoint: .top, endPoint: .bottom)
                        .frame(height: gp.safeAreaInsets.top + 44)
                        .ignoresSafeArea(edges: .top)
                        .allowsHitTesting(false)
                }
                .zIndex(100)

                // Bottom gradient + pinned button
                VStack {
                    Spacer()
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 160)
                        .overlay(
                            Button(action: { navigateAddOwn = true }) {
                                Text("Add my own")
                                    .font(.headline)
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(Color.white)
                                    .cornerRadius(16)
                                    .padding(.horizontal, 16)
                            }
                            .background(
                                NavigationLink(isActive: $navigateAddOwn) {
                                    NewVisionView(initialTitle: "Untitled", initialEmoji: nil, autoFocusEmoji: false)
                                } label: { EmptyView() }
                                .hidden()
                            )
                            .padding(.bottom, 44)
                        )
                }
                .ignoresSafeArea()
            }
            .navigationTitle("New Vision")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(.white)
                    }
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - UI Builders

    private func section(title: String, rows: [[String]]) -> some View {
        VStack(alignment: .leading, spacing: 8.0) {
            Text(title)
                .font(.system(.footnote))
                .foregroundColor(.gray)
            ForEach(0..<rows.count, id: \.self) { r in
                HStack(alignment: .top, spacing: 8.0) {
                    ForEach(rows[r], id: \.self) { item in
                        chip(text: item)
                    }
                }
            }
        }
    }

    private func chip(text: String) -> some View {
        let (emoji, label) = splitEmojiAndText(from: text)
        let isSelected = selectedPreset == text
        return Button(action: { if isSelected { selectedPreset = nil } else { selectedPreset = text } }) {
            HStack(spacing: 6) {
                if let emoji { Text(emoji) }
                Text(label)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 12.0)
            .padding(.vertical, 8.0)
            .frame(height: 37.0, alignment: .center)
            .background(chipBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 8.0, style: .circular)
                    .stroke(isSelected ? Color.white.opacity(0.6) : Color.clear, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8.0, style: .circular))
        }
        .buttonStyle(.plain)
        .background(
            NavigationLink(isActive: Binding(
                get: { selectedPreset == text },
                set: { active in if !active { selectedPreset = nil } }
            )) {
                NewVisionView(initialTitle: splitEmojiAndText(from: text).label,
                              initialEmoji: splitEmojiAndText(from: text).emoji)
            } label: { EmptyView() }
            .hidden()
        )
    }

    private func splitEmojiAndText(from input: String) -> (emoji: String?, label: String) {
        // Expect formats like "🍀 Run" or just "Run"
        let parts = input.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard let first = parts.first else { return (nil, input) }
        if first.unicodeScalars.contains(where: { $0.properties.isEmoji || $0.properties.isEmojiPresentation }) {
            let label = parts.count > 1 ? String(parts[1]) : ""
            return (String(first), label)
        }
        return (nil, input)
    }
}

#Preview {
    VisionIdentityView()
}
