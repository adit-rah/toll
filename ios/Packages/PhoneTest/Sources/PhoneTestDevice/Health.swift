#if os(iOS)
  import Foundation
  import HealthKit
  import PhoneTestSharedDevice
  import UIKit

  /// Reads Health to learn whether it can be read. No sample, and no count of them, is written down.
  @MainActor
  enum Health {
    nonisolated private static let store = HKHealthStore()
    nonisolated private static let sleep = HKCategoryType(.sleepAnalysis)
    nonisolated private static let daylight = HKQuantityType(.timeInDaylight)

    static func ask() async -> Bool {
      guard HKHealthStore.isHealthDataAvailable(),
        Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") != nil
      else { return false }
      return (try? await store.requestAuthorization(toShare: [], read: [sleep, daylight])) != nil
    }

    private static func read() async -> String {
      let query = HKSampleQueryDescriptor(
        predicates: [.categorySample(type: sleep)], sortDescriptors: [], limit: 1)
      do {
        _ = try await query.result(for: store)
        return "ok"
      } catch let error as HKError where error.code == .errorDatabaseInaccessible {
        return "refused"
      } catch {
        return "error-\((error as NSError).code)"
      }
    }

    /// Stays awake for half a minute after the phone is locked, then tries to read.
    static func readWhileLocked() async {
      let task = UIApplication.shared.beginBackgroundTask()
      defer { UIApplication.shared.endBackgroundTask(task) }
      Journal.keep(true, as: "health")
      try? await Task.sleep(for: .seconds(25))
      let locked = !UIApplication.shared.isProtectedDataAvailable
      Journal.add("health.whileLocked", ["read": locked ? await read() : "phone-not-locked"])
    }

    nonisolated private static func isWaiting() async -> Bool {
      Journal.kept(Bool.self, as: "health") == true
        && Journal.entries().last(where: { $0.kind.hasPrefix("health.") })?.kind
          == "health.whileLocked"
    }

    static func readIfBack() async {
      guard UIApplication.shared.isProtectedDataAvailable, await isWaiting() else { return }
      Journal.keep(Bool?.none, as: "health")
      Journal.add("health.unlocked", ["read": await read()])
    }

    static func walked() {
      Journal.keep(Date(), as: "walk")
      Journal.add("daylight.walked")
    }

    /// Written once, the first time the walk's daylight can be read.
    nonisolated static func lookForDaylight() async {
      guard let walk = Journal.kept(Date.self, as: "walk") else { return }
      let predicate = HKQuery.predicateForSamples(
        withStart: walk.addingTimeInterval(-600), end: nil)
      let query = HKSampleQueryDescriptor(
        predicates: [.quantitySample(type: daylight, predicate: predicate)], sortDescriptors: [],
        limit: 1)
      guard let found = try? await query.result(for: store), !found.isEmpty else { return }
      Journal.keep(Date?.none, as: "walk")
      Journal.add("daylight.arrived", ["minutes": "\(Int(Date().timeIntervalSince(walk) / 60))"])
    }
  }
#endif
