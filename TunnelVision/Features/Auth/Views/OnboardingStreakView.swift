import SwiftUI
import RiveRuntime

/// Onboarding screen showing the user's first day streak with flame animation.
/// Design strictly matches StreakDetailSheet.swift styling.
struct OnboardingStreakView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    
    /// Golden streak gradient matching StreakDetailSheet
    private var streakGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 1, green: 0.72, blue: 0.26),
                Color(red: 1, green: 0.91, blue: 0.52)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
    
    /// Rive flame animation (same as StreakDetailSheet)
    private let flameAnimation = RiveViewModel(fileName: "flame_animationff")
    
    /// Current date for calendar
    private let today = Date()
    private let calendar = Calendar.current
    
    /// Animation state for streak number
    @State private var streakCount = 0
    /// Animation state for ignition (background + flame)
    @State private var isIgnited = false
    /// Animation state for calendar checkmark stamp
    @State private var showCheckmark = false
    
    var body: some View {
        ZStack {
            AppBackground()
            
            VStack(spacing: 0) {
                Spacer()
                
                // Flame + Streak Number
                streakHeader
                
                // Subtitle
                Text("Maintain a daily streak by focusing a\nlittle bit every day.")
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
                    .padding(.horizontal, 32)
                    .opacity(isIgnited ? 1 : 0)
                    .offset(y: isIgnited ? 0 : 20)
                
                Spacer()
                
                // Weekly calendar row
                weeklyCalendarCard
                    .padding(.horizontal, 24)
                    .shadow(color: .black.opacity(0.5),
                            radius: 20, x: 0, y: 20) // subtle lift
                    .opacity(isIgnited ? 1 : 0)
                    .offset(y: isIgnited ? 0 : 40)
                
                Spacer()
                
                // Continue button
                PrimaryButton(
                    title: "Start Building",
                    action: {
                        authManager.completeProfileCreation()
                    }
                )
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
                .opacity(isIgnited ? 1 : 0)
            }
        }
        .onAppear {
            // Sequence of animations
            
            // 1. Ignition (Flame BG + Flame)
            withAnimation(.spring(response: 0.8, dampingFraction: 0.7)) {
                isIgnited = true
            }
            
            // 2. Count 0 -> 1 (Slightly delayed to sync with flame rise)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                    streakCount = 1
                }
            }
            
            // 3. The Stamp (Calendar Checkmark)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                    showCheckmark = true
                }
            }
        }
    }
    
    // MARK: - Streak Header (matches StreakDetailSheet styling)
    
    private var streakHeader: some View {
        VStack(spacing: 0) {
            // Flame animation with streak number overlay
            ZStack {
                // Flame
                flameAnimation.view()
                    .frame(width: 120, height: 150)
                    .allowsHitTesting(false)
                    .shadow(color: .black, radius: 20, x: 0, y: 15)
                    .scaleEffect(isIgnited ? 1 : 0.5, anchor: .bottom)
                    .opacity(isIgnited ? 1 : 0)
                
                // Streak number
                Text("\(streakCount)")
                    .font(.system(size: 64, weight: .black))
                    .foregroundStyle(streakGradient)
                    .blendMode(.screen)
                    .contentTransition(.numericText(countsDown: false))
                    .offset(y: 40)
                    .opacity(isIgnited ? 1 : 0)
            }
            .background(
                Image("flame_background")
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(3.2)
                    .offset(y: -80)
                    .allowsHitTesting(false)
                    // Ignition effect: Scale up from small + Fade in
                    .scaleEffect(isIgnited ? 1 : 0.4)
                    .opacity(isIgnited ? 1 : 0)
            )
            
            // DAY STREAK label
            Text("DAY STREAK")
                .font(.system(.title3, weight: .bold))
                .foregroundStyle(streakGradient)
                .tracking(0)
                .offset(y: -5)
                .opacity(isIgnited ? 1 : 0)
        }
    }
    
    // MARK: - Weekly Calendar Card
    
    private var weeklyCalendarCard: some View {
        HStack(spacing: 0) {
            ForEach(weekDays, id: \.date) { day in
                dayColumn(day)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
    }
    
    private func dayColumn(_ day: WeekDay) -> some View {
        VStack(spacing: 8) {
            // Day letter (T, W, T, F, S, S, M)
            Text(day.letter)
                .font(.system(size: 13, weight: .black))
                .foregroundStyle(day.isToday ? .white : .white.opacity(0.4))
            
            // Day number / Icon container
            ZStack {
                if day.isToday {
                    // Today - golden circle with checkmark
                    // Only show the FINAL state if showCheckmark is true
                    // Otherwise show the initial state (the gray number)
                    
                    if showCheckmark {
                        ZStack {
                            Circle()
                                .fill(streakGradient)
                            
                            Image(systemName: "checkmark")
                                .font(.system(size: 16, weight: .black))
                                .foregroundStyle(.black)
                        }
                        .frame(width: 40, height: 40)
                        .transition(.scale.combined(with: .opacity))
                    } else {
                        // Initial state before "stamp"
                        Text("\(day.number)")
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(.white.opacity(0.4))
                            .frame(width: 40, height: 40)
                    }
                    
                } else if day.isFuture {
                    // Future days - just the number (no hourglass)
                    Text("\(day.number)")
                        .font(.system(size: 20, weight: .regular))
                        .foregroundStyle(.white.opacity(0.4))
                        .frame(width: 40, height: 40)
                } else {
                    // Past days - just the number
                    Text("\(day.number)")
                        .font(.system(size: 20, weight: .regular)) // Larger, bolder numbers
                        .foregroundStyle(.white.opacity(0.4))
                        .frame(width: 40, height: 40)
                }
            }
            // Remove bottom day number text, as it's now integrated or removed in the target design
            // The screenshot shows numbers inside the circles for past/future (or hourglass)
            // and just one row of data.
            // Let's hide the bottom row to match the single-row look in the first screenshot,
            // or if the user wants the numbers below, we can add them back.
            // Based on screenshot 1 (black bg): It has T W T F S S M on top, then Checkmark / 24 / ...
            // So we will clutter if we keep the bottom text.

        }
    }
    
    // MARK: - Week Days Data
    
    private var weekDays: [WeekDay] {
        // Get current week starting from today - 3 days to today + 3 days
        var days: [WeekDay] = []
        
        // Logic to show a fixed 7-day week starting on Monday
        // Find the Monday of the current week
        let weekday = calendar.component(.weekday, from: today) // 1 = Sun, 2 = Mon ... 7 = Sat
        // Calculate days to subtract to get to Monday.
        // If today is Sunday (1), we subtract 6 days.
        // If today is Monday (2), we subtract 0 days.
        // If today is Tuesday (3), we subtract 1 day.
        let daysToMonday = (weekday == 1) ? 6 : (weekday - 2)
        
        guard let startOfWeek = calendar.date(byAdding: .day, value: -daysToMonday, to: today) else { return [] }
        

        
        for i in 0..<7 {
            guard let date = calendar.date(byAdding: .day, value: i, to: startOfWeek) else { continue }
            
            let dayNumber = calendar.component(.day, from: date)
            let weekdayIndex = calendar.component(.weekday, from: date)
            let letters = ["S", "M", "T", "W", "T", "F", "S"]
            let letter = letters[weekdayIndex - 1]
            
            // Determine relative time status safely
            let isToday = calendar.isDate(date, inSameDayAs: today)
            // If date is after today
            let isFuture = date > today && !isToday
            
            days.append(WeekDay(
                date: date,
                letter: letter,
                number: dayNumber,
                isToday: isToday,
                isFuture: isFuture
            ))
        }
        
        return days
    }
}

// MARK: - Week Day Model

private struct WeekDay {
    let date: Date
    let letter: String
    let number: Int
    let isToday: Bool
    let isFuture: Bool
}

#Preview {
    let deps = AppDependencies()
    return OnboardingStreakView()
        .withAppDependencies(deps)
}
