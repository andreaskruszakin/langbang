import SwiftUI

struct RankBadgeView: View {
    let rank: Int

    var body: some View {
        Group {
            if rank == 1 { seal(color: .yellow, textColor: Color(red: 0.56, green: 0.27, blue: 0)) }
            else if rank == 2 { seal(color: Color(white: 0.85), textColor: Color(white: 0.35)) }
            else if rank == 3 { seal(color: Color.orange, textColor: Color(red: 0.43, green: 0, blue: 0)) }
            else {
                Text("\(rank)")
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
            }
        }
    }

    private func seal(color: Color, textColor: Color) -> some View {
        ZStack {
            Image(systemName: "seal.fill").foregroundStyle(color)
            Image(systemName: "seal").fontWeight(.regular).foregroundStyle(Color.black.opacity(0.2))
            Text(rank == 1 ? "1" : rank == 2 ? "2" : "3")
                .font(.system(size: 10))
                .fontWeight(.heavy)
                .foregroundStyle(textColor)
                .padding(.top, 1)
        }
        .frame(width: 22, height: 22)
    }
}

#Preview { RankBadgeView(rank: 1).preferredColorScheme(.dark) }


