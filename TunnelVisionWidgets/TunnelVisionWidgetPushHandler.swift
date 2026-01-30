import Foundation
import WidgetKit

@available(iOS 26.0, *)
struct TunnelVisionWidgetPushHandler: WidgetPushHandler {
    init() {}

    func pushTokenDidChange(_ pushInfo: WidgetPushInfo, widgets: [WidgetInfo]) {
        guard widgets.contains(where: { $0.kind == HabitWidgetConstants.kind }) else {
            return
        }
        let token = pushInfo.token.map { String(format: "%02x", $0) }.joined()
        guard !token.isEmpty else { return }
        #if DEBUG
        print("🧩 [WidgetPushHandler] Received widget push token (\(token.prefix(12))...)")
        #endif
        HabitWidgetStorage.saveWidgetPushToken(token)
    }
}
