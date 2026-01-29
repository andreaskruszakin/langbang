import Foundation
import CoreData

// MARK: - Offline Core Data Models

@objc(HabitLocal)
final class HabitLocal: NSManagedObject {
    @NSManaged var id: UUID
    @NSManaged var userId: UUID
    @NSManaged var title: String?
    @NSManaged var emoji: String?
    @NSManaged var habitType: String?
    @NSManaged var recurrenceFrequency: String?
    @NSManaged var recurrenceDaysJSON: String?
    @NSManaged var payloadJSON: Data?
    @NSManaged var createdAt: Date?
    @NSManaged var updatedAt: Date?
    @NSManaged var deletedAt: Date?
    @NSManaged var isSoftDeleted: Bool
}

@objc(OccurrenceLocal)
final class OccurrenceLocal: NSManagedObject {
    @NSManaged var id: UUID
    @NSManaged var habitId: UUID
    @NSManaged var dayKey: String
    @NSManaged var startAt: Date?
    @NSManaged var endAt: Date?
    @NSManaged var updatedAt: Date?
    @NSManaged var isSoftDeleted: Bool
}

@objc(ProgressLocal)
final class ProgressLocal: NSManagedObject {
    @NSManaged var id: UUID
    @NSManaged var occurrenceId: UUID
    @NSManaged var completed: Bool
    @NSManaged var completedAt: Date?
    @NSManaged var value: Double
    @NSManaged var unit: String?
    @NSManaged var isSkipped: Bool
    @NSManaged var updatedAt: Date?
}

@objc(OutboxMutation)
final class OutboxMutation: NSManagedObject {
    @NSManaged var id: UUID
    @NSManaged var type: String
    @NSManaged var entityId: UUID?
    @NSManaged var payloadJSON: Data?
    @NSManaged var createdAt: Date?
    @NSManaged var retryCount: Int16
    @NSManaged var lastError: String?
    @NSManaged var status: String
}

enum OfflineModel {
    static func makeModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()

        let habit = NSEntityDescription()
        habit.name = "HabitLocal"
        habit.managedObjectClassName = NSStringFromClass(HabitLocal.self)
        let habitId = attribute("id", type: .UUIDAttributeType, optional: false)
        let habitUserId = attribute("userId", type: .UUIDAttributeType, optional: false)
        let habitType = attribute("habitType", type: .stringAttributeType)
        habit.properties = [
            habitId,
            habitUserId,
            attribute("title", type: .stringAttributeType),
            attribute("emoji", type: .stringAttributeType),
            habitType,
            attribute("recurrenceFrequency", type: .stringAttributeType),
            attribute("recurrenceDaysJSON", type: .stringAttributeType),
            attribute("payloadJSON", type: .binaryDataAttributeType),
            attribute("createdAt", type: .dateAttributeType),
            attribute("updatedAt", type: .dateAttributeType),
            attribute("deletedAt", type: .dateAttributeType),
            attribute("isSoftDeleted", type: .booleanAttributeType, optional: false)
        ]
        habit.indexes = [
            singleIndex("habit_id_idx", habitId),
            singleIndex("habit_user_id_idx", habitUserId),
            singleIndex("habit_type_idx", habitType)
        ]

        let occurrence = NSEntityDescription()
        occurrence.name = "OccurrenceLocal"
        occurrence.managedObjectClassName = NSStringFromClass(OccurrenceLocal.self)
        let occurrenceId = attribute("id", type: .UUIDAttributeType, optional: false)
        let occurrenceHabitId = attribute("habitId", type: .UUIDAttributeType, optional: false)
        let occurrenceDayKey = attribute("dayKey", type: .stringAttributeType, optional: false)
        occurrence.properties = [
            occurrenceId,
            occurrenceHabitId,
            occurrenceDayKey,
            attribute("startAt", type: .dateAttributeType),
            attribute("endAt", type: .dateAttributeType),
            attribute("updatedAt", type: .dateAttributeType),
            attribute("isSoftDeleted", type: .booleanAttributeType, optional: false)
        ]
        occurrence.indexes = [
            singleIndex("occurrence_id_idx", occurrenceId),
            singleIndex("occurrence_habit_id_idx", occurrenceHabitId),
            singleIndex("occurrence_day_key_idx", occurrenceDayKey)
        ]

        let progress = NSEntityDescription()
        progress.name = "ProgressLocal"
        progress.managedObjectClassName = NSStringFromClass(ProgressLocal.self)
        let progressId = attribute("id", type: .UUIDAttributeType, optional: false)
        let progressOccurrenceId = attribute("occurrenceId", type: .UUIDAttributeType, optional: false)
        progress.properties = [
            progressId,
            progressOccurrenceId,
            attribute("completed", type: .booleanAttributeType, optional: false),
            attribute("completedAt", type: .dateAttributeType),
            attribute("value", type: .doubleAttributeType, optional: false),
            attribute("unit", type: .stringAttributeType),
            attribute("isSkipped", type: .booleanAttributeType, optional: false),
            attribute("updatedAt", type: .dateAttributeType)
        ]
        progress.indexes = [
            singleIndex("progress_id_idx", progressId),
            singleIndex("progress_occurrence_id_idx", progressOccurrenceId)
        ]

        let outbox = NSEntityDescription()
        outbox.name = "OutboxMutation"
        outbox.managedObjectClassName = NSStringFromClass(OutboxMutation.self)
        let outboxId = attribute("id", type: .UUIDAttributeType, optional: false)
        let outboxType = attribute("type", type: .stringAttributeType, optional: false)
        let outboxEntityId = attribute("entityId", type: .UUIDAttributeType)
        let outboxStatus = attribute("status", type: .stringAttributeType, optional: false)
        outbox.properties = [
            outboxId,
            outboxType,
            outboxEntityId,
            attribute("payloadJSON", type: .binaryDataAttributeType),
            attribute("createdAt", type: .dateAttributeType),
            attribute("retryCount", type: .integer16AttributeType, optional: false),
            attribute("lastError", type: .stringAttributeType),
            outboxStatus
        ]
        outbox.indexes = [
            singleIndex("outbox_id_idx", outboxId),
            singleIndex("outbox_type_idx", outboxType),
            singleIndex("outbox_entity_id_idx", outboxEntityId),
            singleIndex("outbox_status_idx", outboxStatus)
        ]

        model.entities = [habit, occurrence, progress, outbox]
        return model
    }

    private static func attribute(
        _ name: String,
        type: NSAttributeType,
        optional: Bool = true
    ) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = type
        attribute.isOptional = optional
        if type == .binaryDataAttributeType {
            attribute.allowsExternalBinaryDataStorage = true
        }
        return attribute
    }

    private static func singleIndex(_ name: String, _ property: NSPropertyDescription) -> NSFetchIndexDescription {
        let element = NSFetchIndexElementDescription(property: property, collationType: .binary)
        return NSFetchIndexDescription(name: name, elements: [element])
    }
}
