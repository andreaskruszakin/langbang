import SwiftUI

struct HabitProgressBar: View {
    let progress: Double // 0…1
    let startLabel: String
    let endLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .leading) {
                // Track with circular corner radius (height/2)
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.quaternary)
                    .frame(height: 16)

                GeometryReader { geo in
                    let width = max(0, min(geo.size.width, geo.size.width * progress))

                    // Fill clipped to same rounded shape (keeps left + right corners rounded)
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(.tertiary)
                        .frame(height: 16)
                        .mask(alignment: .leading) {
                            Rectangle().frame(width: width, height: 16, alignment: .leading)
                        }

                    // Tick markers (stay inside rounded track)
                    HStack {
                        Spacer()
                        Rectangle().fill(.quaternary).frame(width: 1, height: 16)
                        Spacer()
                        Rectangle().fill(.quaternary).frame(width: 1, height: 16)
                        Spacer()
                    }

                    // End marker aligned to top: circle on top, stem directly under it (with slight overlap)
                    let markerX = width
                    let circleDiameter: CGFloat = 8
                    let stemWidth: CGFloat = 2
                    let stemHeight: CGFloat = 17
                    let overlap: CGFloat = 1 // overlap stem into circle to avoid any gap

                    Group {
                        if #available(iOS 26.0, *) {
                            GlassEffectContainer(spacing: 0.0) {
                                VStack(alignment: .center, spacing: 0) {
                                    Circle()
                                        .fill(Color.clear)
                                        .frame(width: circleDiameter, height: circleDiameter)
                                        .glassEffect(.regular.tint(.white).interactive(), in: Circle())

                                    Rectangle()
                                        .fill(Color.clear)
                                        .frame(width: stemWidth, height: stemHeight + overlap)
                                        .glassEffect(.regular.tint(.white).interactive(), in: Rectangle())
                                }
                            }
                            .frame(width: circleDiameter, height: circleDiameter + stemHeight, alignment: .top)
                        } else {
                            VStack(alignment: .center, spacing: -overlap) {
                                Circle()
                                    .fill(.white)
                                    .frame(width: circleDiameter, height: circleDiameter)

                                Rectangle()
                                    .fill(.white)
                                    .frame(width: stemWidth, height: stemHeight + overlap)
                            }
                            .frame(width: circleDiameter, height: circleDiameter + stemHeight, alignment: .top)
                        }
                    }
                    // Center on x (circle is circleDiameter wide) and raise above bar so stem sits on bar
                    .offset(x: markerX - circleDiameter / 2, y: -10)
                    .compositingGroup() // helps avoid any antialias seam on some scales
                }
            }
            .frame(height: 16)

            HStack {
                Text(startLabel).foregroundStyle(.gray)
                Spacer()
                Text(endLabel).foregroundStyle(.gray)
            }
            .font(.footnote)
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        HabitProgressBar(progress: 0.6, startLabel: "22:00", endLabel: "06:00")
            .padding()
    }
    .preferredColorScheme(.dark)
}
