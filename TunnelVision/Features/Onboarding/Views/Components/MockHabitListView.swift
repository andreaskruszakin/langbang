import SwiftUI

struct MockHabitListView: View {
    @State private var animatedRows: Int = 0
    
    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 8) {
                MockHabitRow(
                    emoji: "💧",
                    name: "Drink water",
                    subtitle: "4/8",
                    progress: 0.5,
                    type: .track
                )
                .opacity(animatedRows >= 1 ? 1 : 0)
                .scaleEffect(animatedRows >= 1 ? 1 : 0.95)
                .offset(y: animatedRows >= 1 ? 0 : 10)
                
                MockHabitRow(
                    emoji: "📝",
                    name: "Journal",
                    progress: 0.3,
                    type: .timer
                ) {
                    HStack(spacing: 4) {
                        Text("Remaining")
                            .foregroundStyle(.gray)
                        LiveCountdownView()
                            .foregroundStyle(.white)
                            .monospacedDigit()
                    }
                    .font(.footnote)
                }
                .opacity(animatedRows >= 2 ? 1 : 0)
                .scaleEffect(animatedRows >= 2 ? 1 : 0.95)
                .offset(y: animatedRows >= 2 ? 0 : 10)
                
                MockHabitRow(
                    emoji: "🏃",
                    name: "Exercise",
                    subtitle: "18:00 - 19:00",
                    progress: 0,
                    type: .schedule
                )
                .opacity(animatedRows >= 3 ? 1 : 0)
                .scaleEffect(animatedRows >= 3 ? 1 : 0.95)
                .offset(y: animatedRows >= 3 ? 0 : 10)
                
                MockHabitRow(
                    emoji: "🤬",
                    name: "Don't swear",
                    subtitle: "",
                    progress: 0,
                    type: .track
                )
                .opacity(animatedRows >= 4 ? 1 : 0)
                .scaleEffect(animatedRows >= 4 ? 1 : 0.95)
                .offset(y: animatedRows >= 4 ? 0 : 10)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            
            // Bottom black gradient to make habits fade out
            LinearGradient(
                colors: [.black.opacity(0), .black.opacity(0.8), .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 120)
            .allowsHitTesting(false)
        }
        .onAppear {
            animateRows()
        }
    }
    
    private func animateRows() {
        for i in 1...4 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.12) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    animatedRows = i
                }
            }
        }
    }
}

// MARK: - Mock Habit Row Helper
struct MockHabitRow<Subtitle: View>: View {
    let emoji: String
    let name: String
    let progress: CGFloat
    let type: HabitType
    let subtitleContent: Subtitle
    
    init(
        emoji: String,
        name: String,
        progress: CGFloat,
        type: HabitType,
        @ViewBuilder subtitle: () -> Subtitle
    ) {
        self.emoji = emoji
        self.name = name
        self.progress = progress
        self.type = type
        self.subtitleContent = subtitle()
    }
    
    var body: some View {
        HStack(spacing: 8) {
            // Main Card
            HStack(alignment: .top, spacing: 16) {
                Text(emoji)
                    .font(.system(size: 24))
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.headline)
                        .foregroundStyle(.white)
                    
                    subtitleContent
                }
                
                Spacer()
            }
            .padding(16)
            .background(alignment: .bottom) {
                if type == .timer || type == .schedule {
                    MockProgressStrip(progress: progress)
                }
            }
            .modifier(MainCardGlass())
            
            // Trailing Checkmark Card
            ZStack {
                Image(systemName: "checkmark")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .frame(width: 72, height: 72)
            .modifier(TrailingCardGlass())
        }
    }
}

extension MockHabitRow where Subtitle == Text {
    init(
        emoji: String,
        name: String,
        subtitle: String,
        progress: CGFloat,
        type: HabitType
    ) {
        self.init(
            emoji: emoji,
            name: name,
            progress: progress,
            type: type
        ) {
            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(.gray)
        }
    }
}

struct LiveCountdownView: View {
    // 13:43 = 823 seconds
    @State private var timeRemaining: Int = 823
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    var body: some View {
        Text(formattedTime)
            .onReceive(timer) { _ in
                if timeRemaining > 0 {
                    timeRemaining -= 1
                }
            }
    }
    
    private var formattedTime: String {
        let minutes = timeRemaining / 60
        let seconds = timeRemaining % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

struct MockProgressStrip: View {
    let progress: CGFloat
    
    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                Spacer()
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white.opacity(0.15))
                        .frame(height: 1)
                    
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.white, Color(red: 0.6, green: 0.83, blue: 0.96)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(0, progress) * geo.size.width)
                        .frame(height: 1)
                }
            }
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        MockHabitListView()
            .padding()
    }
}
