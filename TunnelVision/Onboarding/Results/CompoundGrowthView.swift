import SwiftUI

struct CompoundGrowthView: View {
    var onContinue: () -> Void
    
    // Internal flow state
    enum Step {
        case curve
        case consistency
        case timeBlocking
        case leaderboard
    }
    
    @State private var step: Step = .curve
    @State private var hasStartedAnimation = false
    @State private var curveProgress: CGFloat = 0
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            HStack(spacing: 12) {
                // First element (Capsule if curve, else Circle)
                if step == .curve {
                    Capsule()
                    .fill(Color.white.opacity(0.5))
                    .frame(width: 36, height: 9)
                    .transition(.scale)
                } else {
                    Circle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 9, height: 9)
                    .transition(.scale)
                }
                
                // Second element
                if step == .consistency {
                    Capsule()
                    .fill(Color.white.opacity(0.5))
                    .frame(width: 36, height: 9)
                    .transition(.scale)
                } else {
                    Circle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 9, height: 9)
                    .transition(.scale)
                }
                
                // Third element
                if step == .timeBlocking {
                    Capsule()
                    .fill(Color.white.opacity(0.5))
                    .frame(width: 36, height: 9)
                    .transition(.scale)
                } else {
                    Circle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 9, height: 9)
                    .transition(.scale)
                }
                
                // Fourth element (Capsule if leaderboard, else Circle)
                if step == .leaderboard {
                    Capsule()
                    .fill(Color.white.opacity(0.5))
                    .frame(width: 36, height: 9)
                    .transition(.scale)
                } else {
                    Circle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 9, height: 9)
                    .transition(.scale)
                }
            }
            .animation(.easeInOut, value: step)
            .padding(.top, 10)
            
            // Content Switcher
            ZStack {
                if step == .curve {
                    curveContent
                        .transition(.asymmetric(
                            insertion: .opacity,
                            removal: .blurMove(edge: .leading, radius: 80)
                        ))
                } else if step == .consistency {
                    consistencyContent
                        .transition(.asymmetric(
                            insertion: .blurMove(edge: .trailing, radius: 80),
                            removal: .blurMove(edge: .leading, radius: 80)
                        ))
                } else if step == .timeBlocking {
                    timeBlockingContent
                        .transition(.asymmetric(
                            insertion: .blurMove(edge: .trailing, radius: 80),
                            removal: .blurMove(edge: .leading, radius: 80)
                        ))
                } else {
                    leaderboardContent
                        .transition(.asymmetric(
                            insertion: .blurMove(edge: .trailing, radius: 80),
                            removal: .opacity
                        ))
                }
            }
            .animation(.easeInOut(duration: 0.6), value: step)
            
            Spacer()
        }
        .safeAreaInset(edge: .bottom) {
            ZStack {
                Group {
                    if step == .leaderboard {
                        if #available(iOS 26.0, *) {
                            Button(action: handleContinue) {
                                Text("Start Building Habits")
                                    .font(.headline.weight(.semibold))
                                    .foregroundColor(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(.white)
                            .padding(.horizontal, 24)
                        } else {
                            Button(action: handleContinue) {
                                Text("Start Building Habits")
                                    .font(.headline.weight(.semibold))
                                    .foregroundColor(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(Color.white)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 24)
                        }
                    } else {
                        if #available(iOS 26.0, *) {
                            Button(action: handleContinue) {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 48, height: 56)
                            }
                            .buttonStyle(.glass)
                            .contentShape(Circle())
                        } else {
                            Button(action: handleContinue) {
                                Circle()
                                    .fill(Color.white.opacity(0.15))
                                    .frame(width: 64, height: 64)
                                    .overlay {
                                         Image(systemName: "arrow.right")
                                            .font(.system(size: 20, weight: .bold))
                                            .foregroundColor(.white)
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 32)
        }
        .onAppear {
            guard !hasStartedAnimation else { return }
            hasStartedAnimation = true
            
            // Calculate text animation duration
            let words = "Tiny daily actions compound and become a massive change over time".split(separator: " ")
            let textDuration = Double(words.count) * 0.035 + 0.5
            
            // Start curve animation after text completes
            DispatchQueue.main.asyncAfter(deadline: .now() + textDuration) {
                withAnimation(.easeOut(duration: 1.5)) {
                    curveProgress = 1.0
                }
            }
        }
    }
    
    private func handleContinue() {
        if step == .curve {
            withAnimation {
                step = .consistency
            }
        } else if step == .consistency {
            withAnimation {
                step = .timeBlocking
            }
        } else if step == .timeBlocking {
            withAnimation {
                step = .leaderboard
            }
        } else {
            onContinue()
        }
    }
    
    // MARK: - Curve Step Content
    private var curveContent: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 80)
            
            // Word-by-word fade animation
            StaggeredTextView([
                "1% better every day = 37× better in a year"
            ])
            .padding(.horizontal, 24)
            .frame(height: 140, alignment: .top)
            
            Spacer()
            
            // Exponential curve component
            GrowthCurveView(progress: curveProgress)
                .frame(height: 280)
                .padding(.horizontal, 24)
            
            Spacer().frame(height: 60)
        }
    }
    
    // MARK: - Consistency Step Content
    private var consistencyContent: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 80)
            
            // Title
            StaggeredTextView(["Build unbreakable daily habits"])
                .frame(height: 140, alignment: .top)
            
            Spacer().frame(height: 32)
            
            // Mock Habit Rows
            MockHabitListView()
            
            Spacer()
        }
    }
    
    // MARK: - Time Blocking Step Content
    private var timeBlockingContent: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 80)
            
            // Title
            StaggeredTextView(["Block distractions when you need focus"])
                .frame(height: 140, alignment: .top)
            
            Spacer().frame(height: 24)
            
            // Image
            Image("iphone_time_blocking")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .scaleEffect(1.7)
                .offset(y: 80) // Push it down slightly to compensate for the scale
                .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
            
            Spacer()
        }
    }
    
    // MARK: - Leaderboard Step Content
    private var leaderboardContent: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 80)
            
            // Title
            StaggeredTextView(["Turn habits into a game with friends"])
                .frame(height: 140, alignment: .top)
            
            Spacer().frame(height: 32)
            
            // Mock Leaderboard
            MockLeaderboardListView()
            
            Spacer()
        }
    }
}

// MARK: - Custom Blur Transition
struct BlurMoveModifier: ViewModifier {
    let radius: CGFloat
    let offset: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .blur(radius: radius)
            .offset(x: offset)
            .opacity(opacity)
    }
}

extension AnyTransition {
    static func blurMove(edge: Edge, radius: CGFloat) -> AnyTransition {
        let offset: CGFloat = (edge == .leading ? -300 : 300)
        return .modifier(
            active: BlurMoveModifier(radius: radius, offset: offset, opacity: 0),
            identity: BlurMoveModifier(radius: 0, offset: 0, opacity: 1)
        )
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        CompoundGrowthView(onContinue: {})
    }
}
