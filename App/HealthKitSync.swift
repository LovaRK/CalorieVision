import Foundation
import HealthKit
import OSLog
import Observation
import CVDomain
import CVLogFeature

/// Optional, opt-in copy of saved meals to Apple Health (ADR-016). Write-only: the app
/// never reads Health data. Turning it on exports meals logged from that moment on;
/// older history is never back-filled. Edits replace the Health entry; deletes remove it.
@MainActor
@Observable
final class HealthKitSync {
    private static let log = Logger(subsystem: "com.plovark.calorievision", category: "health")

    enum State: Equatable {
        case unavailable
        case off
        case on
        case denied
        case failed(String)
    }

    private(set) var state: State

    @ObservationIgnored private let health = HKHealthStore()
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var running = false
    @ObservationIgnored private var pending = false

    private let enabledKey = "health.enabled"
    private let sinceKey = "health.since"
    private let writtenKey = "health.written"

    private static let writeTypes: [HKQuantityTypeIdentifier] = [
        .dietaryEnergyConsumed, .dietaryProtein, .dietaryCarbohydrates, .dietaryFatTotal, .dietaryFiber
    ]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if !HKHealthStore.isHealthDataAvailable() {
            state = .unavailable
        } else {
            state = defaults.bool(forKey: "health.enabled") ? .on : .off
        }
    }

    private var written: [UUID: String] {
        get {
            let raw = defaults.dictionary(forKey: writtenKey) as? [String: String] ?? [:]
            return Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in
                UUID(uuidString: key).map { ($0, value) }
            })
        }
        set { defaults.set(Dictionary(uniqueKeysWithValues: newValue.map { ($0.key.uuidString, $0.value) }), forKey: writtenKey) }
    }

    private var since: Date {
        defaults.object(forKey: sinceKey) as? Date ?? .distantFuture
    }

    func enable(store: MealStore) async {
        Self.log.notice("enable requested, state=\(String(describing: self.state))")
        guard state != .unavailable else { return }
        // Only quantity types can be requested: HealthKit throws for a correlation type. A food
        // correlation is saved under the permissions of the samples it contains.
        let types = Set(Self.writeTypes.map { HKQuantityType($0) as HKSampleType })
        do {
            try await health.requestAuthorization(toShare: types, read: [])
            Self.log.notice("authorization request returned")
        } catch {
            Self.log.error("authorization failed: \(error.localizedDescription)")
            state = .failed(error.localizedDescription)
            return
        }
        // HealthKit does not say whether the user allowed writing; ask the store.
        let status = health.authorizationStatus(for: HKQuantityType(.dietaryEnergyConsumed))
        Self.log.notice("sharing status raw=\(status.rawValue)")
        guard status == .sharingAuthorized else {
            state = .denied
            return
        }
        defaults.set(true, forKey: enabledKey)
        defaults.set(Date(), forKey: sinceKey)
        state = .on
        await sync(store: store)
    }

    /// After "delete all my data": forget what was written and turn sync off, so a fresh start
    /// does not try to remove entries for meals that no longer exist. Entries already in Health stay.
    func resetAfterErase() {
        defaults.removeObject(forKey: writtenKey)
        defaults.removeObject(forKey: sinceKey)
        defaults.set(false, forKey: enabledKey)
        if state != .unavailable { state = .off }
    }

    /// Stops copying new meals. Entries already in Health are left for the user to manage there.
    func disable() {
        defaults.set(false, forKey: enabledKey)
        state = .off
    }

    /// Call after any meal change. Runs one pass at a time; changes that arrive during a
    /// pass trigger one more pass afterwards.
    func sync(store: MealStore) async {
        guard state == .on else { return }
        if running { pending = true; return }
        running = true
        defer { running = false }
        repeat {
            pending = false
            let plan = store.healthSyncPlan(written: written, since: since)
            guard !plan.isEmpty else { return }
            do {
                var current = written
                if !plan.toRemove.isEmpty {
                    try await remove(ids: plan.toRemove)
                    plan.toRemove.forEach { current[$0] = nil }
                }
                for record in plan.toWrite {
                    // An edited meal is rewritten: remove the old entry first, then save.
                    if current[record.mealID] != nil { try await remove(ids: [record.mealID]) }
                    try await health.save(Self.correlation(for: record))
                    current[record.mealID] = record.fingerprint
                }
                written = current
            } catch {
                state = .failed(error.localizedDescription)
                return
            }
        } while pending
    }

    private func remove(ids: [UUID]) async throws {
        let predicate = HKQuery.predicateForObjects(
            withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: ids.map(\.uuidString)
        )
        let found: [HKCorrelation] = try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKCorrelationType(.food), predicate: predicate,
                limit: HKObjectQueryNoLimit, sortDescriptors: nil
            ) { _, samples, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: (samples as? [HKCorrelation]) ?? []) }
            }
            health.execute(query)
        }
        guard !found.isEmpty else { return }
        let objects: [HKObject] = found.flatMap { Array($0.objects) } + found
        try await health.delete(objects)
    }

    private static func correlation(for record: HealthMealRecord) -> HKCorrelation {
        func sample(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ value: Decimal) -> HKQuantitySample {
            HKQuantitySample(
                type: HKQuantityType(id),
                quantity: HKQuantity(unit: unit, doubleValue: NSDecimalNumber(decimal: value).doubleValue),
                start: record.date, end: record.date
            )
        }
        let samples: Set<HKSample> = [
            sample(.dietaryEnergyConsumed, .kilocalorie(), record.kilocalories),
            sample(.dietaryProtein, .gram(), record.proteinGrams),
            sample(.dietaryCarbohydrates, .gram(), record.carbohydratesGrams),
            sample(.dietaryFatTotal, .gram(), record.fatGrams),
            sample(.dietaryFiber, .gram(), record.fiberGrams)
        ]
        return HKCorrelation(
            type: HKCorrelationType(.food), start: record.date, end: record.date, objects: samples,
            metadata: [
                HKMetadataKeyFoodType: record.name,
                HKMetadataKeySyncIdentifier: record.mealID.uuidString,
                HKMetadataKeySyncVersion: 1
            ]
        )
    }
}
