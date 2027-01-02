import Foundation
import Pages
import Promises

/// When someone falls asleep and wakes up, as they typed it.
struct SleepTimes: Codable, Sendable, Equatable {
  var asleep: TimeOfDay
  var awake: TimeOfDay

  /// What the lock can hold.
  var isPossible: Bool { Numbers.sleepMinutes.contains(minutes) }
  private var minutes: Int { (awake.minutes - asleep.minutes + 1440) % 1440 }

  /// One of the two moved by a step, or nil at the end of what the lock can hold. Times read from
  /// their nights can be past that end, and then a step back goes straight to it.
  func moving(_ side: WritableKeyPath<SleepTimes, TimeOfDay>, by step: Int) -> SleepTimes? {
    var next = self
    next[keyPath: side] = self[keyPath: side].adding(step)
    if next.isPossible { return next }
    let isTooLong = minutes > Numbers.sleepMinutes.upperBound
    let shortens = (side == \.asleep) == (step > 0)
    guard !isPossible, isTooLong == shortens else { return nil }
    let end = isTooLong ? Numbers.sleepMinutes.upperBound : Numbers.sleepMinutes.lowerBound
    next = self
    if side == \.asleep {
      next.asleep = awake.adding(-end)
    } else {
      next.awake = asleep.adding(end)
    }
    return next
  }
}

/// The rows of "What keeps you up?", by the ids the plan knows.
enum KeptUpBy: String, Codable, Sendable, CaseIterable {
  case losesTrack, onlyFreeTime, cantStopThinking, notSleepyYet, troubleSleeping, scheduleChanges
}

/// What setup keeps, so someone who leaves halfway finds every answer again. In its file the answers
/// stand beside `halfway`.
@dynamicMemberLookup public struct SetupKept: Codable, Sendable, Equatable {
  var answers = SetupAnswers()
  /// Setup gone through again, up to "Start". Until then `answers` are still what holds.
  var halfway: SetupAnswers?

  public init() {}

  public init(from decoder: any Decoder) throws {
    answers = try SetupAnswers(from: decoder)
    let held = try decoder.container(keyedBy: CodingKeys.self)
    halfway = (try? held.decodeIfPresent(SetupAnswers.self, forKey: .halfway)) ?? nil
  }

  public func encode(to encoder: any Encoder) throws {
    try answers.encode(to: encoder)
    var kept = encoder.container(keyedBy: CodingKeys.self)
    try kept.encodeIfPresent(halfway, forKey: .halfway)
  }

  private enum CodingKeys: CodingKey { case halfway }

  public var isHalfway: Bool { halfway != nil }

  public subscript<T>(dynamicMember answer: WritableKeyPath<SetupAnswers, T>) -> T {
    get { answers[keyPath: answer] }
    set { answers[keyPath: answer] = newValue }
  }
}

/// What the plan can't hear yet. It would take back an earlier lock that was agreed for tonight, and
/// nothing changes tonight's lock before "Start".
struct Untold: Codable, Sendable, Equatable {
  /// After this night there's nothing left to take back, and the plan hears it when the app opens.
  var night: Night
  var hasTrouble = false
  var answers: [String: [String]] = [:]

  var steps: [PageStep] {
    (hasTrouble ? [.send(.plan(.set(.troubleSleeping, true)))] : [])
      + answers.sorted { $0.key < $1.key }.map {
        .send(.plan(.told(question: $0.key, answers: $0.value)))
      }
  }
}

/// That they have trouble sleeping is only here while the plan can't hear it: the plan keeps that.
public struct SetupAnswers: Codable, Sendable, Equatable {
  /// The last step reached.
  var page: PageID = .setup
  var keepsUp: [KeptUpBy] = []
  /// "What keeps you up?" was answered, also if nothing was ticked.
  var answered = false
  var week: SleepTimes?
  var weekend: SleepTimes?
  /// The plan was given a weekend, so it has to hear when there's none any more.
  var sentWeekend = false
  var bed: TimeOfDay?
  /// When apps lock, for whoever chose that themselves.
  var locks: UsualHours?
  /// The plan was given those, so it has to hear when they're taken back.
  var sentLocks = false
  var justTheLock = false
  var sleepsInDay = false
  /// iPhone's app list has been offered.
  var sawApps = false
  /// They've been past what the app may do for them. Notifications were asked for there.
  var sawOffers = false
  var finished = false
  /// Something was answered while the plan couldn't be read, and it hasn't heard yet.
  var owesThePlan = false
  /// They'd rather choose their apps anew, which waits for "Start" when there's a lock already.
  var choosesApps = false
  var untold: Untold?
  /// The lock was paused until "Start", by setup and not by them.
  var holds = false
  /// The evening after "Start". Nil for whoever finished in a version that didn't write it.
  var firstEvening: Night?
  /// Tonight's line about the widget was tapped.
  var openedWidget = false

  init() {}

  /// Whatever another version didn't write, or this one can't read, is as if it was never answered.
  public init(from decoder: any Decoder) throws {
    let held = try decoder.container(keyedBy: CodingKeys.self)
    func read<T: Decodable>(_ key: CodingKeys) -> T? {
      (try? held.decodeIfPresent(T.self, forKey: key)) ?? nil
    }
    page = read(.page) ?? .setup
    keepsUp = read(.keepsUp) ?? []
    answered = read(.answered) ?? false
    week = read(.week)
    weekend = read(.weekend)
    sentWeekend = read(.sentWeekend) ?? false
    bed = read(.bed)
    locks = read(.locks)
    sentLocks = read(.sentLocks) ?? false
    justTheLock = read(.justTheLock) ?? false
    sleepsInDay = read(.sleepsInDay) ?? false
    sawApps = read(.sawApps) ?? false
    sawOffers = read(.sawOffers) ?? false
    finished = read(.finished) ?? false
    owesThePlan = read(.owesThePlan) ?? false
    choosesApps = read(.choosesApps) ?? false
    untold = read(.untold)
    // Versions that didn't write it had paused by the time they showed the plan.
    holds = read(.holds) ?? (!finished && page == .firstPlan)
    firstEvening = read(.firstEvening)
    openedWidget = read(.openedWidget) ?? false
  }
}

extension OwnKey where Value == SetupKept {
  public static var setup: Self { .init("setup") }
}

extension OwnKey where Value == Bool {
  /// True while someone who has a lock is halfway through setup again. Home reads it by this name.
  public static var setupHalfway: Self { .init("setup.halfway") }
}

extension OwnState {
  static let setupPart = "setup"

  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepSetup(_ command: OwnCommand) -> Bool {
    guard let kept = command.read(as: SetupKept.self, for: Self.setupPart) else { return false }
    self[.setup] = kept
    return true
  }
}

extension SetupKept {
  var saving: [PageStep] {
    (try? OwnCommand(OwnState.setupPart, self)).map { [.send(.own($0))] } ?? []
  }
}
