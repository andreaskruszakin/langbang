import Foundation
import HealthKit

public final class HealthKitHabitHealthDataService: HabitHealthDataServiceProtocol {
    private let healthStore = HKHealthStore()
    private let calendar = Calendar(identifier: .gregorian)

    public init() {}

    public func isAvailable() -> Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public func authorizationStatus(for metric: HabitHealthMetric) -> HabitHealthAuthorizationStatus {
        guard isAvailable(),
              let objectType = objectType(for: metric) else {
            return .denied
        }

        switch healthStore.authorizationStatus(for: objectType) {
        case .notDetermined:
            return .notDetermined
        case .sharingDenied:
            return .denied
        case .sharingAuthorized:
            return .authorized
        @unknown default:
            return .notDetermined
        }
    }

    public func requestReadAuthorization(for metrics: Set<HabitHealthMetric>) async throws -> Bool {
        guard isAvailable() else { return false }
        let readTypes = Set(metrics.compactMap(objectType(for:)))
        guard !readTypes.isEmpty else { return false }

        try await healthStore.requestAuthorization(toShare: [], read: readTypes)
        return true
    }

    public func fetchDailyValue(for metric: HabitHealthMetric, date: Date, timeZone: TimeZone) async throws -> Double {
        guard isAvailable() else { return 0 }
        let interval = dayInterval(containing: date, timeZone: timeZone)
        let predicate = HKQuery.predicateForSamples(
            withStart: interval.start,
            end: interval.end,
            options: [.strictStartDate, .strictEndDate]
        )

        switch metric {
        case .stepCount:
            return try await sumQuantity(
                identifier: .stepCount,
                unit: .count(),
                predicate: predicate
            )
        case .distanceWalkingRunning:
            return try await sumQuantity(
                identifier: .distanceWalkingRunning,
                unit: .meter(),
                predicate: predicate
            )
        case .distanceCycling:
            return try await sumQuantity(
                identifier: .distanceCycling,
                unit: .meter(),
                predicate: predicate
            )
        case .distanceSwimming:
            return try await sumQuantity(
                identifier: .distanceSwimming,
                unit: .meter(),
                predicate: predicate
            )
        case .distanceRowing:
            return try await sumQuantity(
                identifier: .distanceRowing,
                unit: .meter(),
                predicate: predicate
            )
        case .flightsClimbed:
            return try await sumQuantity(
                identifier: .flightsClimbed,
                unit: .count(),
                predicate: predicate
            )
        case .activeEnergyBurned:
            return try await sumQuantity(
                identifier: .activeEnergyBurned,
                unit: .kilocalorie(),
                predicate: predicate
            )
        case .exerciseMinutes:
            return try await sumQuantity(
                identifier: .appleExerciseTime,
                unit: .minute(),
                predicate: predicate
            )
        case .dietaryWater:
            return try await sumQuantity(
                identifier: .dietaryWater,
                unit: .literUnit(with: .milli),
                predicate: predicate
            )
        case .mindfulMinutes:
            return try await sumCategoryDuration(
                identifier: .mindfulSession,
                predicate: predicate
            ) / 60.0
        case .sleepHours:
            let seconds = try await sumSleepSeconds(predicate: predicate)
            return seconds / 3600.0
        }
    }
}

private extension HealthKitHabitHealthDataService {
    func dayInterval(containing date: Date, timeZone: TimeZone) -> DateInterval {
        var calendar = self.calendar
        calendar.timeZone = timeZone
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? date
        return DateInterval(start: start, end: end)
    }

    func objectType(for metric: HabitHealthMetric) -> HKObjectType? {
        switch metric {
        case .stepCount:
            return HKObjectType.quantityType(forIdentifier: .stepCount)
        case .distanceWalkingRunning:
            return HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)
        case .distanceCycling:
            return HKObjectType.quantityType(forIdentifier: .distanceCycling)
        case .distanceSwimming:
            return HKObjectType.quantityType(forIdentifier: .distanceSwimming)
        case .distanceRowing:
            return HKObjectType.quantityType(forIdentifier: .distanceRowing)
        case .flightsClimbed:
            return HKObjectType.quantityType(forIdentifier: .flightsClimbed)
        case .activeEnergyBurned:
            return HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)
        case .exerciseMinutes:
            return HKObjectType.quantityType(forIdentifier: .appleExerciseTime)
        case .dietaryWater:
            return HKObjectType.quantityType(forIdentifier: .dietaryWater)
        case .mindfulMinutes:
            return HKObjectType.categoryType(forIdentifier: .mindfulSession)
        case .sleepHours:
            return HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
        }
    }

    func sumQuantity(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        predicate: NSPredicate
    ) async throws -> Double {
        guard let quantityType = HKObjectType.quantityType(forIdentifier: identifier) else {
            return 0
        }

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: quantityType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let value = statistics?.sumQuantity()?.doubleValue(for: unit) ?? 0
                continuation.resume(returning: value)
            }
            healthStore.execute(query)
        }
    }

    func sumCategoryDuration(
        identifier: HKCategoryTypeIdentifier,
        predicate: NSPredicate
    ) async throws -> TimeInterval {
        guard let categoryType = HKObjectType.categoryType(forIdentifier: identifier) else {
            return 0
        }

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: categoryType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let total = (samples as? [HKCategorySample] ?? []).reduce(0.0) { partial, sample in
                    partial + sample.endDate.timeIntervalSince(sample.startDate)
                }
                continuation.resume(returning: total)
            }
            healthStore.execute(query)
        }
    }

    func sumSleepSeconds(predicate: NSPredicate) async throws -> TimeInterval {
        guard let categoryType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return 0
        }

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: categoryType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let total = (samples as? [HKCategorySample] ?? []).reduce(0.0) { partial, sample in
                    if sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue {
                        return partial
                    }
                    return partial + sample.endDate.timeIntervalSince(sample.startDate)
                }
                continuation.resume(returning: total)
            }
            healthStore.execute(query)
        }
    }
}
