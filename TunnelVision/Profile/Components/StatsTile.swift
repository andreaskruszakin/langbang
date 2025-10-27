import SwiftUI

struct StatsTile<Background: View>: View {
    let title: String
    let value: String
    let accent: Color
    @ViewBuilder var backgroundView: Background

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.12))
                )
            backgroundView
                .allowsHitTesting(false)
                .padding(12)
            VStack(spacing: 6) {
                Text(value)
                    .font(.system(size: 44, weight: .black))
                    .minimumScaleFactor(0.6)
                    .foregroundColor(.white)
                Text(title)
                    .font(.system(.title3, weight: .bold))
                    .foregroundStyle(accent)
                    .multilineTextAlignment(.center)
            }
            .padding(12)
        }
        .frame(height: 120)
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea();
        HStack(spacing: 12) {
            StatsTile(title: "DAY STREAK", value: "7", accent: .yellow) { Color.clear }
            StatsTile(title: "HABITS DONE", value: "50", accent: .cyan) { Color.clear }
        }.padding()
    }.preferredColorScheme(.dark)
}


