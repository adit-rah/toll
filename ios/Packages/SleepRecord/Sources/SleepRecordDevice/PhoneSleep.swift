#if os(iOS)
  import Foundation
  @preconcurrency import HealthKit
  import Promises
  import SavedFiles
  import SavedFilesDevice
  import SleepRecord

  /// Apple Health's sleep and steps on this iPhone, read and never written. Only the app loads it.
  public struct PhoneSleep: SleepReading {
    private let store = HKHealthStore()

    private static var sleep: HKCategoryType { HKCategoryType(.sleepAnalysis) }
    private static var steps: HKQuantityType { HKQuantityType(.stepCount) }
    /// Asked for together, so there's one sheet. iPhone shows only what it hasn't asked yet.
    private static var daylight: HKQuantityType { HKQuantityType(.timeInDaylight) }
    private static var wanted: Set<HKObjectType> { [sleep, steps, daylight] }
    /// What's worth a question of its own. Daylight only goes along when iPhone is asked anyway.
    private static var needed: Set<HKObjectType> { [sleep, steps] }
    /// A locked phone says so at once; this is for a Health that says nothing.
    private static let patience = Duration.seconds(5)
    private static let stepPatience = Duration.seconds(2)
    /// The sheet waits for a person, so this is only for one that never appears.
    private static let answering = Duration.seconds(180)

    private let files: any Filing
    public init(files: any Filing) { self.files = files }

    public func ask() async {
      guard HKHealthStore.isHealthDataAvailable() else { return }
      _ = zones(at: Date(), choosing: true)
      let store = store
      let status = await within(Self.patience) {
        try? await store.statusForAuthorizationRequest(toShare: [], read: Self.wanted)
      }
      guard status != .unnecessary else { return }
      _ = await within(Self.answering) {
        try? await store.requestAuthorization(toShare: [], read: Self.wanted)
      }
    }

    public func hasMoreToAsk() async -> Bool? {
      guard HKHealthStore.isHealthDataAvailable(), zones(at: Date()) != nil else { return nil }
      let store = store
      let status = await within(Self.patience) {
        try? await store.statusForAuthorizationRequest(toShare: [], read: Self.needed)
      }
      return switch status {
      case .shouldRequest: true
      case .unnecessary: false
      default: nil
      }
    }

    public func nights(at now: Date) async -> [SleepDay]? {
      guard HKHealthStore.isHealthDataAvailable() else { return nil }
      // Nothing is read before someone chose it. The zone is noted on every look after that, so that
      // a change is seen close to when it happened.
      guard let phone = zones(at: now) else { return nil }
      let store = store
      // Two days more, so that the oldest night is whole.
      let from = now.addingTimeInterval(Double(-(Numbers.keptDays + 2)) * 86_400)
      return await within(Self.patience) {
        let during = HKQuery.predicateForSamples(withStart: from, end: now)
        let query = HKSampleQueryDescriptor(
          predicates: [.categorySample(type: Self.sleep, predicate: during)],
          sortDescriptors: [SortDescriptor(\.startDate)])
        async let sleeps = query.result(for: store)
        // Steps that can't be read, as before anyone is asked for them, only leave nights out.
        async let walks = Self.steps(in: store, until: now)
        let steps = await walks
        guard let found = try? await sleeps else { return nil }
        let nights = Nights.read(
          found.compactMap(Self.sample), steps: steps ?? [], phone: phone, now: now)
        return Nights.canStand(nights, withSteps: steps != nil) ? nights : nil
      }
    }

    private func zones(at now: Date, choosing: Bool = false) -> ZoneLog? {
      guard let folders = Folders.onPhone(isApp: true) else { return nil }
      return ZoneFile.saw(
        TimeZone.current.identifier, at: now, in: folders.kept, choosing: choosing,
        files: files)
    }

    public func outside(at now: Date) async -> Date? {
      guard HKHealthStore.isHealthDataAvailable(), zones(at: now) != nil else { return nil }
      let store = store
      let from = Calendar.current.startOfDay(for: now)
      return await within(Self.stepPatience) {
        let query = HKSampleQueryDescriptor(
          predicates: [
            .quantitySample(
              type: Self.daylight, predicate: HKQuery.predicateForSamples(withStart: from, end: now)
            )
          ], sortDescriptors: [SortDescriptor(\.endDate)])
        guard let found = try? await query.result(for: store) else { return nil }
        return Daylight.reached(
          found.map {
            DaylightSpell(end: $0.endDate, minutes: $0.quantity.doubleValue(for: .minute()))
          })
      }
    }

    public func changes() -> AsyncStream<Void> {
      AsyncStream(bufferingPolicy: .bufferingNewest(1)) { listening in
        guard HKHealthStore.isHealthDataAvailable() else { return listening.finish() }
        let query = HKObserverQuery(sampleType: Self.sleep, predicate: nil) { _, done, error in
          if error == nil { listening.yield() }
          done()
        }
        let store = store
        listening.onTermination = { _ in store.stop(query) }
        store.execute(query)
      }
    }

    /// There are thousands, so only as far back as a usual time looks, and never so long that the sleep
    /// they stand in for is waited for. Nil when they took too long.
    private static func steps(in store: HKHealthStore, until now: Date) async -> [StepSample]? {
      let from = now.addingTimeInterval(Double(-Numbers.stepDays) * 86_400)
      return await within(Self.stepPatience) {
        let query = HKSampleQueryDescriptor(
          predicates: [
            .quantitySample(
              type: Self.steps,
              predicate: HKQuery.predicateForSamples(withStart: from, end: now))
          ],
          sortDescriptors: [SortDescriptor(\.startDate)])
        // Before anyone is asked for them that's an error, and means none.
        return (try? await query.result(for: store).compactMap(Self.step)) ?? []
      }
    }

    private static func step(_ found: HKQuantitySample) -> StepSample? {
      // Steps typed in by hand don't say when anyone walked.
      guard found.metadata?[HKMetadataKeyWasUserEntered] as? Bool != true else { return nil }
      return StepSample(
        start: found.startDate, end: found.endDate,
        count: found.quantity.doubleValue(for: .count()), device: device(found),
        source: found.sourceRevision.source.bundleIdentifier,
        zone: found.metadata?[HKMetadataKeyTimeZone] as? String)
    }

    private static func device(_ found: HKSample) -> SleepSample.Device {
      (found.sourceRevision.productType ?? "").hasPrefix("Watch") ? .watch : .other
    }

    private static func sample(_ found: HKCategorySample) -> SleepSample? {
      let kind: SleepSample.Kind
      switch HKCategoryValueSleepAnalysis(rawValue: found.value) {
      case .inBed: kind = .inBed
      case .awake: kind = .awake
      case .asleepUnspecified, .asleepCore, .asleepDeep, .asleepREM: kind = .asleep
      default: return nil
      }
      return SleepSample(
        start: found.startDate, end: found.endDate, kind: kind,
        device: device(found),
        source: found.sourceRevision.source.bundleIdentifier,
        typed: found.metadata?[HKMetadataKeyWasUserEntered] as? Bool ?? false,
        zone: found.metadata?[HKMetadataKeyTimeZone] as? String)
    }
  }
#endif
