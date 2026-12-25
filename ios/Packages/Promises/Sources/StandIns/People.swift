import Foundation
import Promises

/// Twelve made-up people. Every part is tried on all of them. `asleep` and `awake` are the usual times;
/// `spread` is how many minutes a night moves either way.
public struct Person: Sendable, Identifiable {
  public let id: String
  public var asleep: TimeOfDay
  public var awake: TimeOfDay
  public var weekendLater = 0
  public var spread = 20
  public var from: TimesFrom = .sleep(nights: 28)
  public var situation: Situation = []
  /// What they said keeps them up.
  public var keepsUp: Set<KeepsUp> = []
  public var drinksCoffeeLate = false
  public var needsAnAlarm = false
  /// Ticked "I fall asleep during the day" on the health question.
  public var sleepyByDay = false
  /// They answered the health question with "None of these". Without it nobody knows they were asked.
  public var isHealthClear = false
  public var timeZone = "America/Toronto"
  public var friends = 0

  public enum KeepsUp: String, Sendable, CaseIterable {
    case losesTrack, onlyFreeTime, cantStopThinking, notSleepyYet, troubleSleeping, scheduleChanges
  }

  public var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: timeZone) ?? .gmt
    return calendar
  }
}

public enum People {
  public static let losesTrack = Person(
    id: "loses-track", asleep: .init(23, 40), awake: .init(7),
    keepsUp: [.losesTrack, .onlyFreeTime],
    drinksCoffeeLate: true, needsAnAlarm: true, friends: 4)
  public static let lateScroller = Person(
    id: "late-scroller", asleep: .init(1), awake: .init(7), keepsUp: [.losesTrack], friends: 1)
  public static let nightOwl = Person(
    id: "night-owl", asleep: .init(3), awake: .init(10, 30), weekendLater: 60,
    keepsUp: [.notSleepyYet, .onlyFreeTime], timeZone: "America/Los_Angeles")
  public static let cantStopThinking = Person(
    id: "cant-stop-thinking", asleep: .init(0, 5), awake: .init(7), keepsUp: [.cantStopThinking])
  public static let weekendShifter = Person(
    id: "weekend-shifter", asleep: .init(23, 30), awake: .init(7), weekendLater: 150,
    keepsUp: [.notSleepyYet], needsAnAlarm: true)
  public static let stepsOnly = Person(
    id: "steps-only", asleep: .init(22, 50), awake: .init(6, 40), spread: 35, from: .steps(days: 21)
  )
  public static let typedTimes = Person(
    id: "typed-times", asleep: .init(23), awake: .init(6, 30), from: .typed)
  public static let shiftWorker = Person(
    id: "shift-worker", asleep: .init(9), awake: .init(16), spread: 180,
    situation: [.shifts, .justTheLock], keepsUp: [.scheduleChanges], timeZone: "America/Chicago")
  public static let newParent = Person(
    id: "new-parent", asleep: .init(22, 30), awake: .init(6), spread: 90, situation: .newBaby)
  public static let insomnia = Person(
    id: "insomnia", asleep: .init(1, 30), awake: .init(6, 30), spread: 75,
    situation: [.troubleSleeping, .justTheLock], keepsUp: [.troubleSleeping])
  public static let sleepsFine = Person(
    id: "sleeps-fine", asleep: .init(22, 30), awake: .init(6, 45), spread: 10, friends: 20)
  /// A time zone half an hour off the others, and no snow.
  public static let farFriend = Person(
    id: "far-friend", asleep: .init(23, 15), awake: .init(6, 45), timeZone: "Asia/Kolkata",
    friends: 2)

  public static let all = [
    losesTrack, lateScroller, nightOwl, cantStopThinking, weekendShifter, stepsOnly, typedTimes,
    shiftWorker, newParent, insomnia, sleepsFine, farFriend,
  ]
}

/// Numbers that look random and are the same every time, so a failure can be run again.
public struct Dice: RandomNumberGenerator, Sendable {
  private var state: UInt64
  public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

  public mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
