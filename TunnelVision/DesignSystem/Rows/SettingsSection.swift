import SwiftUI

// MARK: - Section wrapper with standardized header
struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    init(title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.gray)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            content()
                .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
                .clipShape(.rect(cornerRadius: 16))
                .padding(.horizontal, 16)
        }
    }
}

#Preview {
    ZStack { AppBackground()
        SettingsSection(title: "SECTION") {
            Text("Content").foregroundStyle(.white).padding()
        }
        .padding(.top, 20)
    }.preferredColorScheme(.dark)
}

