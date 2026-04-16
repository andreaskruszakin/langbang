# TunnelVisionNotificationService

iOS **Notification Service Extension** that lifts Screen Time shields the moment
an approved-unlock push arrives — **even when the main TunnelVision app is fully
terminated**. Without this, the requester had to tap the notification (or re-open
the app) for `LimitsBlockingService.grantTemporaryAccess(…)` to run; now the shield
is already down by the time the banner slides in.

## How it works

1. `sendUnlockRequestNotification` edge function adds two things to the APNs payload
   on an "approved" request:
   - `"mutable-content": 1` on the `aps` dict
   - an `approval` dict with `request_id`, `app_token`, `category_token`, `duration_minutes`

2. iOS receives the push, spawns `NotificationService.appex` in a separate process,
   and calls `NotificationService.didReceive(_:withContentHandler:)`. This happens
   *before* the user sees the banner, with ~30s of runtime and ~150MB of memory.

3. `ShieldUnlockApplier`:
   - Appends a `TemporaryAccessGrantData` (keyed by `request_id`, so it dedupes with
     the main app's own write path) to the shared app-group UserDefaults key
     `limits.temporaryAccessGrants`.
   - Reads every blocking source of truth (persistent limit blocks, active scheduled
     habit blocks, active daily-limit threshold blocks, active timers, temporary
     access grants), merges them, and writes the final shield set to
     `ManagedSettingsStore(named: "TunnelVision.Blocking")`.

4. `contentHandler(content)` fires → banner is displayed. Facebook (or whatever app
   was requested) is already openable.

If anything fails — token decode error, authorization missing, app group unreachable —
we still deliver the notification; tapping it foregrounds the app, which runs
`processApprovedRequests` as the existing fallback.

## File map

| File | Purpose |
|------|---------|
| `NotificationService.swift` | NSE entry point. Thin — delegates to `ShieldUnlockApplier`. |
| `ApprovalPayload.swift` | Parses the `approval` dict out of `userInfo`. |
| `BlockingSharedTypes.swift` | **Mirrored** from `DeviceActivityMonitorExtension.swift`. Must stay in sync. |
| `ShieldUnlockApplier.swift` | **Mirrored** shield-merge logic from the DAM. Must stay in sync. |
| `Info.plist` | Declares `NSExtensionPointIdentifier = com.apple.usernotifications.service`. |
| `TunnelVisionNotificationService.entitlements` | `family-controls` + shared app group. |

## Keeping mirrored code in sync with the DeviceActivityMonitor

The two extensions compose shields identically. When you change
`DeviceActivityMonitorExtension.applyMergedShields(…)` or any of its data models
or app-group key names, **also** update:
- `BlockingSharedTypes.swift` (types + `BlockingStorageKeys`)
- `ShieldUnlockApplier.recomposeShields()` (merge order + exemption rules)

A mismatch here means the NSE and DAM will write inconsistent shields.

## Dev portal / signing

Automatic signing in Xcode handles most of this, but on first build:

1. Open `TunnelVision.xcodeproj` in Xcode
2. Select the `TunnelVisionNotificationService` target → **Signing & Capabilities**
3. Confirm team `65FW8ZLXPG`, bundle ID `com.davidpukha.TunnelVision.TunnelVisionNotificationService`
4. Xcode will request a provisioning profile for the new bundle ID. Family Controls
   is inherited because the parent app already has the capability — no new Apple
   approval needed.

## Testing

1. Build and run on a physical device (Family Controls is a no-op on simulator).
2. Force-quit TunnelVision from the app switcher.
3. From a friend's account, approve an outstanding unlock request.
4. Observe: banner appears and the requested app is already unshielded when you tap it.
5. Check Console.app for logs from subsystem `com.davidpukha.TunnelVision.NotificationService`.

If the NSE doesn't fire, verify:
- `"mutable-content": 1` is in the payload (check edge function logs for the
  `included_approval_payload` flag in the response)
- The user granted notification permission to TunnelVision
- The extension bundle shows up under Settings → TunnelVision → Notifications

## Regenerating the Xcode target

If the `TunnelVisionNotificationService` target is ever removed from the project,
re-add it with:

```
ruby scripts/add_notification_service_extension.rb
```

The script is idempotent for the "add target" path but does not reconcile build
settings on an existing target — if you need to adjust settings, edit the target
manually in Xcode or in `TunnelVision.xcodeproj/project.pbxproj`.
