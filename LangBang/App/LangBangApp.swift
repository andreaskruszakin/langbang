import AVFoundation
import SwiftUI

@main
struct LangBangApp: App {
    @State private var app = AppModel()

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .overlay { DayStartBanner() }
                .environment(app)
                .preferredColorScheme(.dark)
        }
    }
}
