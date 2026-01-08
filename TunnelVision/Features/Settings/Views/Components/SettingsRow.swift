import SwiftUI

// MARK: - Generic settings row
struct SettingsRow: View {
    let icon: String
    let title: String
    var value: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon).font(.system(size: 22)).foregroundStyle(.white).frame(width: 36)
                Text(title).font(.system(size: 18)).foregroundStyle(.white)
                Spacer()
                if let value { Text(value).foregroundStyle(.gray) }
                Image(systemName: "chevron.right").foregroundStyle(.gray)
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 20)
        }
        .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea()
        SettingsRow(icon: "star", title: "Sample", value: "Value") {}
            .padding()
    }.preferredColorScheme(.dark)
}


