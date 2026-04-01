import Foundation
import Supabase

/// Handles registration of device tokens for push notifications.
public final class PushNotificationService: PushNotificationServiceProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }
    
    /// Registers the device's APNs token with Supabase for the given user.
    public func registerDeviceToken(_ token: String, for userId: UUID) {
        #if DEBUG
        print("📲 [PushNotificationService] Registering device token: \(token)")
        #endif
        
        Task {
            do {
                struct DeviceTokenPayload: Encodable {
                    let user_id: String
                    let token: String
                    let platform: String
                    let updated_at: String
                }

                let now = Date.now.toISO8601()
                let payload = DeviceTokenPayload(
                    user_id: userId.uuidString,
                    token: token,
                    platform: "ios",
                    updated_at: now
                )

                _ = try await client.from("device_tokens")
                    .upsert(payload, onConflict: "user_id,token")
                    .execute()

                #if DEBUG
                print("✅ [PushNotificationService] Device token registered successfully")
                #endif
            } catch {
                #if DEBUG
                print("❌ [PushNotificationService] Token registration failed: \(error.localizedDescription)")
                #endif
            }
        }
    }

    /// Registers the widget push token with Supabase for the given user.
    public func registerWidgetToken(_ token: String, for userId: UUID) {
        #if DEBUG
        print("🧩 [PushNotificationService] Registering widget token: \(token)")
        #endif

        Task {
            do {
                struct WidgetTokenPayload: Encodable {
                    let user_id: String
                    let token: String
                    let updated_at: String
                }

                let now = Date.now.toISO8601()
                let payload = WidgetTokenPayload(
                    user_id: userId.uuidString,
                    token: token,
                    updated_at: now
                )

                _ = try await client.from("widget_push_tokens")
                    .upsert(payload, onConflict: "user_id,token")
                    .execute()

                #if DEBUG
                print("✅ [PushNotificationService] Widget token registered successfully")
                #endif
            } catch {
                #if DEBUG
                print("❌ [PushNotificationService] Widget token registration failed: \(error.localizedDescription)")
                #endif
            }
        }
    }
}
