import Foundation

enum SupabaseEnumMapper {
    static func toDomain(_ value: PublicSchema.FrequencyType) -> FrequencyType {
        FrequencyType(rawValue: value.rawValue) ?? .daily
    }

    static func toDomain(_ value: PublicSchema.ProgressUnit) -> ProgressUnit {
        ProgressUnit(rawValue: value.rawValue) ?? .reps
    }

    static func toDomain(_ value: PublicSchema.FriendStatus) -> FriendStatus {
        FriendStatus(rawValue: value.rawValue) ?? .pending
    }

    static func toSupabase(_ value: FrequencyType) -> PublicSchema.FrequencyType {
        PublicSchema.FrequencyType(rawValue: value.rawValue) ?? .daily
    }

    static func toSupabase(_ value: ProgressUnit) -> PublicSchema.ProgressUnit {
        PublicSchema.ProgressUnit(rawValue: value.rawValue) ?? .reps
    }

    static func toSupabase(_ value: FriendStatus) -> PublicSchema.FriendStatus {
        PublicSchema.FriendStatus(rawValue: value.rawValue) ?? .pending
    }
}
