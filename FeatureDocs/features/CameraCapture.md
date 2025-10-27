# Feature: Camera Capture

- Status: In Progress
- Owner: App Team
- Last Updated: 2025-10-24
- Platforms: iOS 18+

## 1. Goal / Purpose
- Fast, fluid capture with Single/Dual modes and glass-styled UI.

## 2. Behavior Overview
- Swipe-right from Home to reveal live camera underlay.
- Single: one shot using current camera.
- Dual: capture back then selfie sequentially.

## 3. User Flow
1. Edge-swipe → reveal camera; bars slide with Home.
2. Tap shutter → capture; in Dual, prompt for second.
3. On success → PostCompletion.

## 4. Technical Notes
- Views: `CameraCaptureView`, components (`CameraTopBar`, `CameraShutterBar`, `CameraZoomRing`, `CameraPreviewView`).
- ViewModel: `CameraViewModel` (modes, flash, flip, session control).
- Session: `CameraSession` (AVFoundation queue, start/stop/switch).
- Performance: start/stop on background queue; prebuild session graph.

## 5. Design Notes
- Center 3:4 framed preview, controls outside frame.
- White shutter; zoom ring shows SF Symbols in selfie.
- Drag to close; interactive offset.

## 6. Open Questions / To-Do
- [ ] Haptic patterns for capture/dual handoff.
- [ ] Failure/permission states.
