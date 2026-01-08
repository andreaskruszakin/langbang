import SwiftUI

struct CameraShutterButton: View {
    let color: Color
    let enabled: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: { if enabled { onTap() } }) {
            ZStack {
                VStack {}
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(color, ignoresSafeAreaEdges: [])
                    .contentShape(RoundedRectangle(cornerRadius: 50.0, style: .circular)) // for hit testing
                    .clipShape(RoundedRectangle(cornerRadius: 50.0, style: .circular))
            }
            .padding(6.0)
            .frame(width: 82.0, height: 82.0)
            .background(Color(red: 0.22745, green: 0.22745, blue: 0.23605), ignoresSafeAreaEdges: [])
            .contentShape(RoundedRectangle(cornerRadius: 50.0, style: .circular)) // for hit testing
            .clipShape(RoundedRectangle(cornerRadius: 50.0, style: .circular))
        }
        .accessibilityLabel("Capture")
        .disabled(!enabled)
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea() }
        .overlay(CameraShutterButton(color: .white, enabled: true, onTap: {}))
}
