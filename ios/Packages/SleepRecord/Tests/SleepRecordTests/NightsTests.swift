import Foundation
import Promises
import SleepRecord
import Testing

struct OneWriterTests {
  @Test func aWatchsStagesAreOneNight() {
    let night = [
      asleep(at(10, 23, 30), at(11, 1)), asleep(at(11, 1, 10), at(11, 3)),
      asleep(at(11, 3, 40), at(11, 7)),
    ]
    #expect(read(night) == [day(at(10, 23, 30), at(11, 7))])
  }

  @Test func inBedAndAwakeAreNotSleep() {
    let bed = SleepSample(start: at(10, 22), end: at(11, 8), kind: .inBed, source: "phone")
    let awake = SleepSample(start: at(10, 22), end: at(10, 23), kind: .awake, source: "watch")
    #expect(read([bed]).isEmpty)
    #expect(read([bed, awake, asleep(at(10, 23), at(11, 7))]) == [day(at(10, 23), at(11, 7))])
  }

  @Test func aLongWakeInTheNightIsStillOneNight() {
    let broken = [asleep(at(10, 23), at(11, 2)), asleep(at(11, 4, 30), at(11, 7))]
    #expect(read(broken) == [day(at(10, 23), at(11, 7))])
  }

  @Test func anEveningDozeIsNotWhenTheyFellAsleep() {
    let doze = [asleep(at(10, 20), at(10, 20, 40)), asleep(at(10, 23), at(11, 7))]
    #expect(read(doze) == [day(at(10, 23), at(11, 7))])
  }

  @Test func napsAreNotNights() {
    #expect(read([asleep(at(10, 14), at(10, 15, 30))]).isEmpty)
    #expect(read([asleep(at(10, 13), at(10, 17))]).isEmpty)
    let both = [asleep(at(10, 13), at(10, 14)), asleep(at(10, 23), at(11, 7))]
    #expect(read(both) == [day(at(10, 23), at(11, 7))])
  }

  @Test func someoneWhoSleepsByDayHasNights() {
    let mornings = [asleep(at(10, 9), at(10, 16)), asleep(at(11, 9, 30), at(11, 15, 30))]
    #expect(read(mornings).count == 2)
    #expect(read([asleep(at(10, 13), at(10, 20))]).count == 1)
  }

  @Test func oneNightIsTheLongestSleepInIt() {
    let two = [asleep(at(10, 13), at(10, 18, 30)), asleep(at(10, 23), at(11, 7))]
    #expect(read(two) == [day(at(10, 23), at(11, 7))])
  }

  @Test func absurdRecordsAreLeftOut() {
    #expect(read([asleep(at(10, 23), at(10, 22))]).isEmpty)
    #expect(read([asleep(at(10, 23), at(11, 0))]).isEmpty)
    #expect(read([asleep(at(10, 20), at(11, 11))]).isEmpty)
    #expect(read([asleep(at(10, 23), at(13, 7))]).isEmpty)
    #expect(read([asleep(at(29, 23), at(30, 13))], now: at(30, 12)).isEmpty)
    // One broken record doesn't swallow the good night beside it.
    let beside = [asleep(at(8, 0), at(12, 0)), asleep(at(10, 23), at(11, 7))]
    #expect(read(beside) == [day(at(10, 23), at(11, 7))])
  }
}

struct SeveralWritersTests {
  let watch = asleep(at(10, 23, 30), at(11, 6, 45))

  @Test func theyAreNeverAddedTogether() {
    let ring = asleep(at(10, 23, 10), at(11, 7), from: "ring", device: .other)
    #expect(read([watch, ring]) == [day(at(10, 23, 30), at(11, 6, 45))])
  }

  @Test func aWatchThatRanOutIsNotBelievedOverAFullNight() {
    let flat = asleep(at(10, 23), at(11, 2, 30))
    let ring = asleep(at(10, 23, 10), at(11, 7), from: "ring", device: .other)
    #expect(read([flat, ring]) == [day(at(10, 23, 10), at(11, 7))])
  }

  @Test func whatTheyTypedBeatsWhatWasMeasured() {
    let typed = asleep(at(10, 1), at(10, 5), from: "health", device: .other, typed: true)
    let corrected = asleep(at(11, 0, 30), at(11, 6), from: "health", device: .other, typed: true)
    #expect(read([watch, corrected]) == [day(at(11, 0, 30), at(11, 6))])
    #expect(read([watch, typed]).count == 2)
  }

  @Test func aTypedNapDoesNotReplaceTheNight() {
    let nap = asleep(at(10, 15), at(10, 16), from: "health", device: .other, typed: true)
    #expect(read([watch, nap]) == [day(at(10, 23, 30), at(11, 6, 45))])
  }

  @Test func theOrderTheyComeInChangesNothing() {
    let ring = asleep(at(10, 23, 10), at(11, 7), from: "ring", device: .other)
    let other = asleep(at(10, 23, 10), at(11, 7), from: "app", device: .other)
    #expect(read([ring, other, watch]) == read([watch, other, ring]))
  }
}

struct ChangingRecordTests {
  let first = asleep(at(10, 23), at(11, 7))
  let third = asleep(at(12, 23), at(13, 7))

  @Test func aMissingNightIsNotThereAtAll() {
    #expect(read([first, third]).map(\.asleep) == [first.start, third.start])
    #expect(read([]).isEmpty)
  }

  @Test func addedOrDeletedDaysLaterItIsThereOrGone() {
    let late = asleep(at(11, 23), at(12, 7))
    #expect(read([first, third, late]).count == 3)
    #expect(read([third]) == [day(third.start, third.end)])
  }
}
