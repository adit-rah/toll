import Promises
import Words

/// One stop on the way through a day: a time of theirs and what's true about it. Every time is one the
/// plan gave. A stop that doesn't fit someone isn't there.
struct Stop: Sendable, Equatable {
  let kind: Kind
  let time: TimeOfDay
  let above: Phrase
  let value: Phrase
  let heading: Phrase
  /// Nil when what's true about it isn't for them to act on.
  let words: Phrase?
  let last: Phrase?

  enum Kind: Sendable, CaseIterable {
    case wake, goOutside, coffee, dimLights, lock, asleep, awakeAtNight
  }

  static func all(_ now: Snapshot) -> [Stop] {
    Kind.allCases.compactMap { of($0, now) }
  }

  /// In these, no sentence has a sleep time in it.
  static let noSleepTimes: Situation = [
    .justTheLock, .troubleSleeping, .healthCaution, .newBaby, .shifts,
  ]
  /// In these nobody hears that an earlier night would do them good.
  static let noAdvice: Situation = [.hardTime, .ill]

  static func sleepsInDay(_ now: Snapshot) -> Bool {
    let hides = !now.situation.isDisjoint(with: noSleepTimes)
    let asleep = hides ? nil : now.facts.value(.asleep, at: now.now)
    return (now.plan?.line(.lock)?.time ?? asleep)
      .map { Numbers.dayHours.contains($0.hour) } == true
  }

  /// The switches that are off, on the settings pages.
  static let switchedOff = OwnKey<Set<String>>("settings.off")

  /// The stop's words promise a lock, so the time is the lock's own. One they started early by hand
  /// isn't what an evening is like.
  private static func locksAt(_ now: Snapshot) -> TimeOfDay? {
    guard now.plan?.line(.lock) != nil, now.lock.outlook.willLock, let span = now.lock.span
    else { return nil }
    if case .locked(let locked) = now.lock.state, locked.early { return nil }
    let clock = now.calendar.dateComponents([.hour, .minute], from: span.lock)
    return TimeOfDay(clock.hour ?? 0, clock.minute ?? 0)
  }

  static func of(_ kind: Kind, _ now: Snapshot) -> Stop? {
    let words = LearnWords()
    func line(_ kind: PlanLineKind) -> PlanLine? { now.plan?.line(kind) }
    let curtains = now.facts.value(.opensCurtains, at: now.now) == true
    func make(_ time: TimeOfDay, _ above: Phrase, value: Phrase? = nil, _ last: Phrase?) -> Stop {
      let clock = Format.time(time)
      let theirs = line(.reminder) == nil ? words.lockIs(clock) : words.losesTrack(clock)
      // It speaks of earlier nights, which a yes to the health question takes away.
      // "Go when it's light" isn't for someone who can't.
      let says = kind != .goOutside || !(now.situation.contains(.healthCaution) || curtains)
      return Stop(
        kind: kind, time: time, above: above, value: value ?? Phrase(clock),
        heading: words.heading(kind), words: says ? words.about(kind) ?? theirs : nil, last: last)
    }
    let hides = !now.situation.isDisjoint(with: noSleepTimes)
    let asleep = hides ? nil : now.facts.value(.asleep, at: now.now)
    let awake = hides ? nil : now.facts.value(.awake, at: now.now)
    // The words are about mornings and nights, which aren't theirs.
    if sleepsInDay(now), kind != .lock, kind != .coffee { return nil }

    switch kind {
    case .wake:
      return awake.map { make($0, words.wakeAt, words.canWakeYou(at: Format.time($0))) }
    case .goOutside:
      guard let outside = line(.goOutside) else { return nil }
      let reminds = now.own[switchedOff]?.contains("planLines") == true ? nil : words.widgetReminds
      guard let time = outside.time else {
        let from = line(.unlock)?.time ?? awake
        return from.map {
          make(
            $0.adding(Numbers.lightAfterWaking),
            curtains ? words.openTheCurtains : words.goOutside, value: words.whenLight,
            reminds)
        }
      }
      return make(time, curtains ? words.openTheCurtains : words.outsideBy, reminds)
    case .coffee:
      return line(.lastCoffee)?.time.map { make($0, words.coffeeBy, words.countsBack) }
    case .dimLights:
      return line(.dimLights)?.time.map { make($0, words.dimAt, words.getsDarker) }
    case .lock:
      return locksAt(now).map {
        make($0, SharedWords().appsLockAt, words.locks(now.lock.apps))
      }
    case .asleep:
      guard now.situation.isDisjoint(with: noAdvice) else { return nil }
      return asleep.map { make($0, words.asleepAround, words.movesSlowly) }
    case .awakeAtNight:
      return asleep.map {
        make($0.adding(Numbers.awakeAfterAsleep), words.awakeAt, words.keepsPlan)
      }
    }
  }
}

enum Numbers {
  /// Well into the night, for someone lying awake.
  static let awakeAfterAsleep = 210
  /// Which hour the picture is at when it's still dark on waking.
  static let lightAfterWaking = 60
  /// A lock that starts in these is for someone who sleeps by day.
  static let dayHours = 6..<18
}
