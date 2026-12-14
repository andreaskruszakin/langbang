import AVFoundation
import SwiftUI

@main
struct LangBangApp: App {
    @State private var app = AppModel()
    /// Stills for screenshots (`-freezeAt`) skip the opening so the first frame is the app.
    @State private var opening = LaunchOptions.current.freezeAt == nil

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            if SpillLab.isOn { SpillLab() } else {
            RootView()
                .overlay { DayStartBanner() }
                .overlay {
                    if opening { Preloader { opening = false } }
                }
                .overlay(alignment: .topLeading) { CardHapticTraceView() }
                .modifier(CardsStillFromSystem())
                .environment(app)
                .preferredColorScheme(.dark)
                .task {
                    await TalkBang.warmUp()
                    await CardFinish.warmUp()
                }
            }
        }
    }
}
