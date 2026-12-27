import Foundation
import PlanEngine
import Promises
import SleepRecord
import Testing

private func walk(
  _ start: Date, _ count: Double = 400, minutes: Double = 5, from source: String = "phone",
  zone: String? = nil
) -> StepSample {
  StepSample(
    start: start, end: start.addingTimeInterval(minutes * 60), count: count, source: source,
    zone: zone)
}

/// Up and about between two moments, a walk every twenty minutes.
private func up(_ from: Date, _ to: Date) -> [StepSample] {
  stride(from: from.timeIntervalSince1970, through: to.timeIntervalSince1970 - 300, by: 1200)
    .map { walk(Date(timeIntervalSince1970: $0), 200) }
}

/// The evening of 10 December to 23:00, and the morning of the 11th from 7:00.
private let evening = up(at(10, 9), at(10, 23))
private let morning = up(at(11, 7), at(11, 11))

private func nights(_ samples: [StepSample], phone: ZoneLog? = nil) -> [SleepDay] {
  Steps.read(samples, phone: phone ?? stayed(until: at(30, 12)), now: at(30, 12))
}

private func night(_ asleep: Date, _ wake: Date, zone: String = toronto) -> SleepDay {
  SleepDay(asleep: asleep, wake: wake, zone: zone, from: .steps)
}

private let usual = night(at(10, 22, 45), at(11, 7))

struct StepsTests {
  @Test func theLongQuietIsTheNight() {
    #expect(nights(evening + morning) == [usual])
  }

  @Test func aDayUnderFiveHundredStepsIsNoNight() {
    #expect(nights([walk(at(10, 12), 200), walk(at(10, 23), 100)] + morning).isEmpty)
    #expect(nights(morning).isEmpty)
  }

  @Test(arguments: [(30.0, 1.0), (120, 3)])
  func aTripInTheNightDoesNotEndIt(_ count: Double, _ minutes: Double) {
    let trip = walk(at(11, 3), count, minutes: minutes)
    #expect(nights(evening + [trip] + morning) == [night(at(10, 22, 45), at(11, 7))])
  }

  @Test func aNightCutInTwoIsLeftOut() {
    #expect(nights(evening + up(at(11, 2, 40), at(11, 3, 20)) + morning).isEmpty)
  }

  @Test func aFewStepsTooSoonToTellLeaveItOut() {
    #expect(nights(evening + [walk(at(11, 0, 30), 30)] + morning).isEmpty)
  }

  @Test func aShortWalkAndNotLongInBedIsNotSure() {
    let early = walk(at(11, 5), 130)
    #expect(nights(evening + [early] + morning).isEmpty)
  }

  @Test func aPhoneLeftAllDayIsNotASleep() {
    let left = evening + up(at(11, 7), at(11, 8)) + up(at(11, 18), at(11, 22))
    #expect(nights(left) == [usual])
  }

  @Test func aDaySleeperIsRead() {
    let shift = up(at(10, 18), at(11, 8, 20)) + up(at(11, 16), at(11, 20))
    #expect(nights(shift) == [night(at(11, 8, 5), at(11, 16))])
  }

  @Test func aZoneChangeThatNightLeavesItOut() {
    var phone = ZoneLog()
    phone.saw(toronto, at: at(1, 12))
    phone.saw(toronto, at: at(10, 23, 30))
    phone.saw("Europe/Paris", at: at(11, 6))
    phone.saw("Europe/Paris", at: at(30, 12))
    #expect(nights(evening + morning, phone: phone).isEmpty)
    let written = evening + [walk(at(11, 7), 400, zone: "Europe/Paris")]
    #expect(nights(written).isEmpty)
  }

  @Test(arguments: [(3, 7), (10, 31)])
  func theClocksChangingIsStillOneNight(_ month: Int, _ day: Int) {
    let next = calendar().date(byAdding: .day, value: 1, to: at(day, 12, month: month))!
    let date = calendar().component(.day, from: next)
    let after = calendar().component(.month, from: next)
    let samples =
      up(at(day, 9, month: month), at(day, 23, month: month))
      + up(at(date, 7, month: after), at(date, 10, month: after))
    #expect(
      nights(samples)
        == [night(at(day, 22, 45, month: month), at(date, 7, month: after))])
  }

  @Test func twoCountingTheSameStepsAreNotAddedUp() {
    let both = [walk(at(10, 22), 300), walk(at(10, 22), 300, from: "watch")]
    #expect(nights(both + morning).isEmpty)
  }

  @Test func oneRecordOverHoursSaysNothing() {
    let long = walk(at(11, 2), 40, minutes: 180)
    #expect(nights(evening + [long] + morning).isEmpty)
  }

  @Test func tooShortAndTooLongAreNotNights() {
    #expect(nights(evening + up(at(11, 1, 30), at(11, 3))).isEmpty)
    #expect(nights(evening + up(at(11, 13, 30), at(11, 15))).isEmpty)
  }

  @Test func healthsSleepWinsAndStepsFillTheRest() {
    let steps = evening + morning + up(at(11, 18), at(11, 23)) + up(at(12, 7), at(12, 9))
    let read = Nights.read(
      [asleep(at(10, 23, 30), at(11, 6, 30))], steps: steps, phone: stayed(until: at(30, 12)),
      now: at(30, 12))
    #expect(read == [day(at(10, 23, 30), at(11, 6, 30)), night(at(11, 22, 45), at(12, 7))])
  }

  @Test func sleepTooUnsureToUseStillKeepsStepsOut() {
    let read = Nights.read(
      [asleep(at(11, 1), at(11, 2))], steps: evening + morning, phone: stayed(until: at(30, 12)),
      now: at(30, 12))
    #expect(read.isEmpty)
  }

  /// Sixty nights of someone who doesn't keep the phone on them the whole time.
  @Test func madeUpNightsAreCloseToTheTruth() {
    var seed: UInt64 = 7
    func roll(_ below: Int) -> Int {
      seed = seed &* 6_364_136_223_846_793_005 &+ 1
      return Int((seed >> 33) % UInt64(below))
    }
    var samples: [StepSample] = []
    var truth: [(asleep: Date, wake: Date)] = []
    let first = at(1, 9, month: 9)
    for index in 0..<60 {
      let nine = calendar().date(byAdding: .day, value: index, to: first)!
      let asleep = nine.addingTimeInterval(Double(13 * 3600 + roll(90) * 60))
      let wake = asleep.addingTimeInterval(Double(6 * 3600 + roll(150) * 60))
      // The phone is put down up to a quarter of an hour before sleep, now and then far longer,
      // and picked up a little after waking.
      let down = asleep.addingTimeInterval(Double(-(roll(6) == 0 ? 50 : roll(15)) * 60))
      let picked = wake.addingTimeInterval(Double(roll(8) == 0 ? 45 * 60 : roll(12) * 60))
      samples += up(nine, down) + [walk(down.addingTimeInterval(-300), 40)]
      if roll(3) == 0 { samples.append(walk(asleep.addingTimeInterval(4 * 3600), 25, minutes: 1)) }
      samples += [walk(picked, 90)] + up(picked.addingTimeInterval(600), nine + 86_400)
      truth.append((asleep, wake))
    }
    let read = Steps.read(samples, phone: stayed(until: at(30, 12)), now: at(30, 12))
    let close = read.filter { night in
      truth.contains {
        abs($0.asleep.timeIntervalSince(night.asleep)) <= 1200
          && abs($0.wake.timeIntervalSince(night.wake)) <= 1200
      }
    }
    print("made-up nights: \(read.count) read, \(close.count) within 20 min, of \(truth.count)")
    #expect(read.count >= 50)
    #expect(Double(close.count) >= Double(read.count) * 0.6)
  }
}

/// The plan forgets the nights it had when it's given new ones.
@Test func stepsThatTookTooLongDontEmptyThePlan() {
  let day = SleepDay(asleep: .distantPast, wake: .now, zone: "America/Toronto")
  let few = Array(repeating: day, count: 6)
  #expect(!Nights.canStand([], withSteps: false))
  #expect(!Nights.canStand(few, withSteps: false))
  #expect(Nights.canStand(few + [day], withSteps: false))
  #expect(Nights.canStand([], withSteps: true))
}
