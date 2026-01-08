import SwiftUI

struct EchoIntroView: View {
    @State private var showSheet = false
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            // Animated Ethereal Light
            EtherealLightView()
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                Spacer()
                
                // Title and Subtitle
                VStack(spacing: 16) {
                    Text("Echo")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: .white.opacity(0.2), radius: 10, x: 0, y: 0) // Subtle glow on text
     
                }
                .padding(.bottom, 20)
                
                // Features List
                VStack(alignment: .leading, spacing: 30) {
                    FeatureRow(
                        icon: "rectangle.and.text.magnifyingglass",
                        title: "See your blind spots",
                        subtitle: "Echo helps you notice patterns you usually miss."
                    )
                    
                    FeatureRow(
                        icon: "person.spatialaudio.fill", // Represents screentime
                        title: "Reduce mental noise",
                        subtitle: "Short reflections that bring more awareness, less noise."
                    )
                    
                    FeatureRow(
                        icon: "apple.meditate",
                        title: "Build better habits",
                        subtitle: "Echo uses your reflections to help you tighten your routines and stay consistent."
                    )
                }
                .padding(.horizontal, 20)
                
                Spacer()
                
                // Bottom Button
                Group {
                    if #available(iOS 26.0, *) {
                        Button(action: {
                            showSheet = true
                        }) {
                            Text("Set up")
                                .font(.system(size: 17, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.glassProminent)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 120)
                    } else {
                        Button(action: {
                            showSheet = true
                        }) {
                            Text("Set up")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white)
                                .cornerRadius(30) // Fully rounded
                                .shadow(color: .white.opacity(0.1), radius: 10, x: 0, y: 5)
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 80)
                    }
                }
            }
        }
        .sheet(isPresented: $showSheet) {
            EchoReflectSheet()
                 .presentationDetents([.large]) // Force large only
                .presentationDragIndicator(.visible)
        }
    }
}

struct EtherealLightView: View {
    @State private var animate = false
    
    var body: some View {
        ZStack {
            // Central Spotlight Beam
            // A tall, narrow ellipse that mimics a beam of light coming from the top
            Ellipse()
                .fill(Color.white.opacity(0.4))
                .frame(width: 40, height: 800) // Tall and relatively narrow
                .blur(radius: 150) // Heavy blur to soften edges into a glow
                .offset(y: -450) // Positioned at the top, extending down
                .scaleEffect(x: animate ? 1.1 : 1.0, y: 1.0) // Subtle breathing width
            
            // Core Hotspot (Brighter top center)
            Circle()
                .fill(Color.white.opacity(0.6))
                .frame(width: 100, height: 200)
                .blur(radius: 80)
                .offset(y: -450)
            
            // Cool Blue Tint (Subtle atmosphere)
            Ellipse()
                .fill(Color(red: 0.6, green: 0.8, blue: 1.0).opacity(0.2))
                .frame(width: 400, height: 600)
                .blur(radius: 120)
                .offset(y: -400)
        }
        .blendMode(.screen) // Ensures it adds light to the black background
        .onAppear {
            withAnimation(Animation.easeInOut(duration: 4).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}

struct FeatureRow: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundColor(.white)
                .frame(width: 30, height: 30) // Fixed width for alignment
                .shadow(color: .white.opacity(0.3), radius: 5, x: 0, y: 0)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                
                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true) // Allow wrapping
            }
        }
    }
}

struct EchoIntroView_Previews: PreviewProvider {
    static var previews: some View {
        EchoIntroView()
            .preferredColorScheme(.dark)
    }
}
