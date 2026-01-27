//
//  TunnelVisionWidgetsLiveActivity.swift
//  TunnelVisionWidgets
//
//  Created by David Pukha on 27/01/2026.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct TunnelVisionWidgetsAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        // Dynamic stateful properties about your activity go here!
        var emoji: String
    }

    // Fixed non-changing properties about your activity go here!
    var name: String
}

struct TunnelVisionWidgetsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TunnelVisionWidgetsAttributes.self) { context in
            // Lock screen/banner UI goes here
            VStack {
                Text("Hello \(context.state.emoji)")
            }
            .activityBackgroundTint(Color.cyan)
            .activitySystemActionForegroundColor(Color.black)

        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI goes here.  Compose the expanded UI through
                // various regions, like leading/trailing/center/bottom
                DynamicIslandExpandedRegion(.leading) {
                    Text("Leading")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Trailing")
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Bottom \(context.state.emoji)")
                    // more content
                }
            } compactLeading: {
                Text("L")
            } compactTrailing: {
                Text("T \(context.state.emoji)")
            } minimal: {
                Text(context.state.emoji)
            }
            .widgetURL(URL(string: "http://www.apple.com"))
            .keylineTint(Color.red)
        }
    }
}

extension TunnelVisionWidgetsAttributes {
    fileprivate static var preview: TunnelVisionWidgetsAttributes {
        TunnelVisionWidgetsAttributes(name: "World")
    }
}

extension TunnelVisionWidgetsAttributes.ContentState {
    fileprivate static var smiley: TunnelVisionWidgetsAttributes.ContentState {
        TunnelVisionWidgetsAttributes.ContentState(emoji: "😀")
     }
     
     fileprivate static var starEyes: TunnelVisionWidgetsAttributes.ContentState {
         TunnelVisionWidgetsAttributes.ContentState(emoji: "🤩")
     }
}

#Preview("Notification", as: .content, using: TunnelVisionWidgetsAttributes.preview) {
   TunnelVisionWidgetsLiveActivity()
} contentStates: {
    TunnelVisionWidgetsAttributes.ContentState.smiley
    TunnelVisionWidgetsAttributes.ContentState.starEyes
}
