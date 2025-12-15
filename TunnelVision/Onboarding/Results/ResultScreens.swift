import SwiftUI

struct OnboardingResults {
    let potentialHoursPerDay: Double
    let monthlyLossHours: Int
    let yearlyHoursLost: Int
    let yearlyDaysLost: Int
    let yearlyProtectedHours: Int

    init(potentialHours: Double, distractionHours: Double, consistentDays: Double) {
        potentialHoursPerDay = potentialHours

        let monthlyDistraction = distractionHours * 30
        let missedSessions = max(0, (30 - consistentDays) * 0.5)
        let totalMonthlyLoss = monthlyDistraction + missedSessions
        monthlyLossHours = Int(round(totalMonthlyLoss))

        let yearlyHours = totalMonthlyLoss * 12
        yearlyHoursLost = Int(round(yearlyHours))
        yearlyDaysLost = Int(round(yearlyHours / 24.0))

        yearlyProtectedHours = Int(round(potentialHours * 365))
    }
}

struct ProcessingView: View {
    var progress: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()

            Text("Processing...")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .center)

            let clamped = min(max(progress, 0), 1)
            
            ProgressView(value: clamped)
                .progressViewStyle(.linear)
                .tint(.white)
                .padding(.horizontal)
                .frame(maxWidth: .infinity, alignment: .leading)
                .scaleEffect(x: 1, y: 1.2, anchor: .center)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: clamped)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 20)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct BadNewsView: View {
    let results: OnboardingResults
    var onContinue: () -> Void

    var body: some View {
        ResultShell(
            accent: .pink,
            title: "The truth:",
            number: formattedHours(results.yearlyHoursLost),
            subtitle: "You're on track to lose this many hours this year to distraction and inconsistency.",
            footnote: "That's \(formattedDays(results.yearlyDaysLost)) full days where you could've been building momentum.",
            buttonTitle: "Continue",
            onButton: onContinue
        )
    }
}

struct GoodNewsView: View {
    let results: OnboardingResults
    var onContinue: () -> Void

    private var dailyText: String {
        hoursDecimalFormatter.string(from: NSNumber(value: results.potentialHoursPerDay)) ?? "\(results.potentialHoursPerDay)"
    }

    var body: some View {
        ResultShell(
            accent: .green,
            title: "The good news:",
            number: formattedHours(results.yearlyProtectedHours),
            subtitle: "Protect just \(dailyText) hours each day and you gain back this much time this year.",
            footnote: "Enough to completely change your trajectory.",
            buttonTitle: "I'm ready",
            onButton: onContinue
        )
    }
}

private struct ResultShell: View {
    let accent: Color
    let title: String
    let number: String
    let subtitle: String
    let footnote: String
    let buttonTitle: String
    var onButton: () -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.gray)

                Text(number)
                    .font(.system(size: 58, weight: .heavy))
                    .foregroundStyle(accent)

                Text(subtitle)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)

                Text(footnote)
                    .font(.body)
                    .foregroundStyle(.gray)
            }

            Spacer()

            if #available(iOS 26.0, *), !reduceTransparency {
                Button(action: onButton) {
                    Text(buttonTitle)
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.glassProminent)
                .tint(.white)
            } else {
                Button(action: onButton) {
                    Text(buttonTitle)
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.black)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white)
                        )
                }
                .buttonStyle(.plain)
                .clipShape(Capsule(style: .continuous))
            }
        }
        .padding(.horizontal, 4)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private func formattedHours(_ value: Int) -> String {
    hoursFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
}

private func formattedDays(_ value: Int) -> String {
    hoursFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
}

private let hoursFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = 0
    formatter.groupingSeparator = Locale.current.groupingSeparator
    return formatter
}()

private let hoursDecimalFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = 1
    formatter.minimumFractionDigits = 0
    formatter.groupingSeparator = Locale.current.groupingSeparator
    return formatter
}()

#Preview("Processing") {
    ZStack {
        Color.black.ignoresSafeArea()
        ProcessingView(progress: 0.65)
    }
    .preferredColorScheme(.dark)
}

#Preview("Bad news") {
    ZStack {
        Color.black.ignoresSafeArea()
        BadNewsView(results: .init(potentialHours: 2.5, distractionHours: 2.5, consistentDays: 18)) {}
            .padding()
    }
    .preferredColorScheme(.dark)
}

#Preview("Good news") {
    ZStack {
        Color.black.ignoresSafeArea()
        GoodNewsView(results: .init(potentialHours: 2.5, distractionHours: 2.5, consistentDays: 18)) {}
            .padding()
    }
    .preferredColorScheme(.dark)
}
