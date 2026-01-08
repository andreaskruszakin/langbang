import SwiftUI
import UIKit

struct CameraShutterBar: View {
    @Binding var mode: CameraViewModel.CaptureMode
    let isFlippable: Bool
    let onDismiss: () -> Void
    let onFlip: () -> Void
    let onModeChanged: () -> Void
    private let barHeight: CGFloat = 76

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 49, height: 49)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 64))
                    .foregroundStyle(.white)
            }
            .frame(maxHeight: .infinity)
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                Spacer(minLength: 8)
                Picker("Mode", selection: $mode) {
                    Text("SINGLE").tag(CameraViewModel.CaptureMode.single)
                    Text("DUAL").tag(CameraViewModel.CaptureMode.dual)
                }
                .pickerStyle(.segmented)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                Spacer(minLength: 8)
            }
            .frame(maxWidth: .infinity)
            .onChange(of: mode) { _, _ in onModeChanged() }
            .onAppear {
                let appearance = UISegmentedControl.appearance()
                appearance.setTitleTextAttributes([.foregroundColor: UIColor(.yellow)], for: .selected)
            }
            Spacer(minLength: 0)
            Button(action: onFlip) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 22))
                    .frame(width: 49, height: 49)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 64))
                    .foregroundStyle(isFlippable ? .white : .gray)
            }
            .disabled(!isFlippable)
            .frame(maxHeight: .infinity)
        }
        .frame(height: barHeight)
        .padding(.horizontal, 16)
        .padding(.bottom, 0)
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea() }
        .overlay(
            CameraShutterBar(
                mode: .constant(.single),
                isFlippable: true,
                onDismiss: {},
                onFlip: {},
                onModeChanged: {}
            )
        )
}
