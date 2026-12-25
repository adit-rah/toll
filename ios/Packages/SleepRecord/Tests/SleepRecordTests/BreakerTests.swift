import Foundation
import PlanEngine
import Promises
import SleepRecord
import StandIns
import Synchronization
import Testing

/// Gaps and missing facts in Health, followed as far as the usual times the plan works out.
struct BreakerTests {
  private final class Held: PlanStore {
    private let data = Mutex<Data?>(nil)
    func read() -> PlanStored { data.withLock { $0.map { .data($0) } ?? .nothing } }
    func write(_ new: Data) { data.withLock { $0 = new } }
    func delete() { data.withLock { $0 = nil } }
  }

  /// Twenty evenings, 9 to 28 December, each written the same way.
  private func nights(_ one: (Int) -> [SleepSample]) -> [SleepSample] {
    (9...28).flatMap(one)
  }

  private func usual(_ read: [SleepDay], zone: String = toronto) -> (TimeOfDay?, TimeOfDay?) {
    let now = at(29, 18, zone: zone)
    let held = calendar(zone)
    let planner = Planner(
      store: Held(), lock: StandInLock(People.losesTrack), calendar: { held })
    planner.read(nights: read, at: now)
    let facts = planner.facts(at: now)
    return (facts.value(.asleep, at: now), facts.value(.awake, at: now))
  }

  /// Awake a little over an hour before dawn, then asleep again until half past six.
  @Test func sleepAfterAnEarlyWakingStillCounts() {
    let samples = nights {
      [asleep(at($0, 23), at($0 + 1, 4)), asleep(at($0 + 1, 5, 5), at($0 + 1, 6, 30))]
    }
    #expect(usual(read(samples)).1 == TimeOfDay(6, 30))
  }

  /// The watch comes off at 3, while the phone still has them in bed until 7.
  @Test func aWatchTakenOffIsNotAWakingAtThree() {
    let samples = nights {
      [
        asleep(at($0, 23), at($0 + 1, 3)),
        SleepSample(start: at($0, 22, 50), end: at($0 + 1, 7), kind: .inBed, source: "phone"),
      ]
    }
    #expect(usual(read(samples)).1 != TimeOfDay(3))
  }

  /// A ring that names no zone, read the day they land in Tokyo.
  @Test func aFlightDoesNotMoveTheNightsAlreadySlept() {
    let samples = nights { [asleep(at($0, 23), at($0 + 1, 7), from: "ring", device: .other)] }
    let now = at(29, 18, zone: "Asia/Tokyo")
    var phone = stayed(toronto, until: at(28, 12))
    phone.saw("Asia/Tokyo", at: now)
    let landed = Nights.read(samples, phone: phone, now: now)
    #expect(usual(landed, zone: "Asia/Tokyo").0 == TimeOfDay(23))
  }

  /// Three writers, a stage every few minutes, 90 nights: about 50,000 samples.
  @Test func fiftyThousandSamplesAreQuick() {
    let start = at(1, 23, month: 9)
    let samples = (0..<90).flatMap { night in
      ["watch", "ring", "app"].flatMap { source in
        (0..<185).map { stage in
          let from = start.addingTimeInterval(Double(night * 86_400 + stage * 150))
          return asleep(from, from.addingTimeInterval(150), from: source)
        }
      }
    }
    var found: [SleepDay] = []
    let took = ContinuousClock().measure { found = read(samples) }
    print("TOOK", samples.count, took)
    #expect(found.count == 90 && took < .seconds(5))
  }
}
