import SwiftUI

struct HabitPhotoStack: View {
    let backURL: String
    let frontURL: String?
    let habitName: String

    private let tileSize = CGSize(width: 190, height: 250)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                HabitPhotoPanel(imageURL: backURL, width: tileSize.width, height: tileSize.height)

                if let frontURL {
                    HabitPhotoPanel(imageURL: frontURL, width: tileSize.width, height: tileSize.height)
                }
            }

            HabitPhotoLabel(text: habitName)
        }
    }
}

#Preview {
    HabitPhotoStack(
        backURL: "https://picsum.photos/400/600",
        frontURL: "https://picsum.photos/401/600",
        habitName: "Content Creation"
    )
    .padding()
    .background(Color.black)
}

