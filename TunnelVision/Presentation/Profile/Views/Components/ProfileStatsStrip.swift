import SwiftUI
import RiveRuntime

struct ProfileStatsStrip: View {
    let streakDays: Int
    let habitsDone: Int
    let factory: PresentationDependencyFactory
    var isOwnProfile: Bool = true
    @State private var animate = false
    @State private var showStreakDetail = false

    var body: some View {
        HStack(spacing: 0) {
            if isOwnProfile {
                Button(action: { showStreakDetail = true }) {
                    statCard(number: streakDays, title: "DAY STREAK", color: Color(red: 1.0, green: 0.99572, blue: 0.27205))
                }
                .buttonStyle(.plain)
            } else {
                statCard(number: streakDays, title: "DAY STREAK", color: Color(red: 1.0, green: 0.99572, blue: 0.27205))
            }
            
            StyledDivider()
            
            statCard(number: habitsDone, title: "HABITS DONE", color: Color(red: 0.50949, green: 0.89951, blue: 1.0))
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.2)))
        .clipped()
        .sheet(isPresented: $showStreakDetail) {
            StreakDetailSheet(streakCount: streakDays, factory: factory)
        }
    }

    private func statCard(number: Int, title: String, color: Color) -> some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                if title == "DAY STREAK" {
                    RiveViewModel(fileName: "flame_animationff").view()
                        .ignoresSafeArea()
                        .frame(width: 80, height: 110)
                        .allowsHitTesting(false)
                        .padding(.bottom, 0)
                } else {
                    // Gradient-filled, blurred, and symbolEffect-rotating SF Symbol
                    Image(systemName: "sparkle")
                        .font(.system(size: 54, weight: .bold))
                        .imageScale(.large)
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    color,                      // primary color
                                    color.opacity(0.8),         // mid stop
                                    Color.black.opacity(0.6)    // subtle highlight
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .symbolEffect(.rotate, value: animate)
                        .frame(width: 80, height: 110)
                        .blur(radius: 3.0)
                        .allowsHitTesting(false)
                        .padding(.bottom, 0)
                        .onAppear { animate.toggle() }
                }

                Text("\(number)")
                    .font(.system(size: 40, weight: .black))
                    .foregroundStyle(color)
                    .blendMode(.screen)
                    .padding(.bottom, 4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .allowsTightening(true)
                    .monospacedDigit()
            }
            Text(title)
                .font(.system(.title3, weight: .bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

#Preview {
    let factory = MockAppContainer()
    ZStack { AppBackground()
        ProfileStatsStrip(streakDays: 7, habitsDone: 50, factory: factory)
            .padding()
    }.preferredColorScheme(.dark)
}
