#if os(iOS)
  import Foundation
  @preconcurrency import HealthKit
  import Promises
  import SavedFiles
  import SavedFilesDevice
  import SleepRecord

  /// Apple Health's sleep on this iPhone, read and never written. Only the app loads it.
  public struct PhoneSleep: SleepReading {
    private let store = HKHealthStore()

    private static var sleep: HKCategoryType { HKCategoryType(.sleepAnalysis) }
    /// A locked phone says so at once; this is for a Health that says nothing.
    private static let patience = Duration.seconds(5)
    /// The sheet waits for a person, so this is only for one that never appears.
    private static let answering = Duration.seconds(180)

    private let files: any Filing
    public init(files: any Filing) { self.files = files }

    public func ask() async {
      guard HKHealthStore.isHealthDataAvailable() else { return }
      _ = zones(at: Date(), choosing: true)
      let store = store
      let status = await within(Self.patience) {
        try? await store.statusForAuthorizationRequest(toShare: [], read: [Self.sleep])
      }
      guard status != .unnecessary else { return }
      _ = await within(Self.answering) {
        try? await store.requestAuthorization(toShare: [], read: [Self.sleep])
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
        let query = HKSampleQueryDescriptor(
          predicates: [
            .categorySample(
              type: Self.sleep,
              predicate: HKQuery.predicateForSamples(withStart: from, end: now))
          ],
          sortDescriptors: [SortDescriptor(\.startDate)])
        guard let found = try? await query.result(for: store) else { return nil }
        return Nights.read(found.compactMap(Self.sample), phone: phone, now: now)
      }
    }

    private func zones(at now: Date, choosing: Bool = false) -> ZoneLog? {
      guard let folders = Folders.onPhone(isApp: true) else { return nil }
      return ZoneFile.saw(
        TimeZone.current.identifier, at: now, in: folders.kept, choosing: choosing,
        files: files)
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

    private static func sample(_ found: HKCategorySample) -> SleepSample? {
      let kind: SleepSample.Kind
      switch HKCategoryValueSleepAnalysis(rawValue: found.value) {
      case .inBed: kind = .inBed
      case .awake: kind = .awake
      case .asleepUnspecified, .asleepCore, .asleepDeep, .asleepREM: kind = .asleep
      default: return nil
      }
      let product = found.sourceRevision.productType ?? ""
      return SleepSample(
        start: found.startDate, end: found.endDate, kind: kind,
        device: product.hasPrefix("Watch") ? .watch : .other,
        source: found.sourceRevision.source.bundleIdentifier,
        typed: found.metadata?[HKMetadataKeyWasUserEntered] as? Bool ?? false,
        zone: found.metadata?[HKMetadataKeyTimeZone] as? String)
    }
  }
#endif
