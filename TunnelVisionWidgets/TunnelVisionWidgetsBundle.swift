//
//  TunnelVisionWidgetsBundle.swift
//  TunnelVisionWidgets
//
//  Created by David Pukha on 27/01/2026.
//

import WidgetKit
import SwiftUI

@main
struct TunnelVisionWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TunnelVisionWidgets()
        TunnelVisionWidgetsLiveActivity()
        TunnelVisionWidgetsControl()
    }
}
