import Foundation
import Promises

/// "Play something to listen to", from the tap to the last word. Whatever speaks keeps this, asks it for
/// each next thing, and tells it when something else, such as a call, takes the speaker and gives it
/// back. It decides everything else.
public struct Listening: Codable, Sendable, Equatable {
  public private(set) var topic: VoiceTopic
  /// What has been said this night, in order. Playing again the same night goes on from here.
  public private(set) var said: [String] = []
  private var night: Night
  /// 10 minutes from the tap, whatever comes between: it never talks later than it said it would.
  public private(set) var ends: Date
  private var state: State

  private enum State: Codable, Sendable, Equatable {
    case playing
    case interrupted(at: Date)
    /// Interrupted for too long to go on by itself. "Play" goes on with the time that's left.
    case leftOff
    case over
  }

  public enum Next: Sendable, Equatable {
    /// Say this, and ask again after `VoiceNumbers.between`.
    case say(String)
    /// Something else has the speaker. Ask again when it's over.
    case wait
    case stop
  }

  /// `before` is what was kept from the last time, if anything was.
  public init(
    _ topic: VoiceTopic, after before: Listening? = nil, at now: Date, in calendar: Calendar
  ) {
    self.topic = topic
    night = Night(containing: now, in: calendar)
    state = .playing
    ends = now.addingTimeInterval(VoiceNumbers.playsFor)
    guard let before, before.night == night else { return }
    said = before.said
    if before.hasTimeLeft(at: now) { ends = before.ends }
  }

  public mutating func interrupted(at now: Date) {
    guard state == .playing else { return }
    state = isOver(at: now) ? .over : .interrupted(at: now)
  }

  /// Whether the voice may go on by itself: a voice that starts long after wakes someone.
  public func mayGoOn(at now: Date) -> Bool {
    if case .interrupted = state { !isOver(at: now) } else { false }
  }

  /// The interruption is over. `goesOn` is false when iPhone won't have the voice back.
  public mutating func resumed(at now: Date, goesOn: Bool) {
    guard case .interrupted = state else { return }
    state = goesOn && mayGoOn(at: now) ? .playing : .leftOff
  }

  public mutating func stop() { state = .over }

  /// Interrupted, and not stopped by anyone or by the 10 minutes.
  public func hasTimeLeft(at now: Date) -> Bool {
    switch state {
    case .interrupted, .leftOff: now < ends
    case .playing, .over: false
    }
  }

  public func isOver(at now: Date) -> Bool {
    switch state {
    case .over, .leftOff: true
    case .playing: now >= ends
    case .interrupted(let at):
      now >= ends || now.timeIntervalSince(at) >= VoiceNumbers.shortBreak
    }
  }

  /// What to say now. Never the same thing twice in a night, and nothing that shares a word with the
  /// one before, so no two seem to belong together.
  public mutating func next(at now: Date, using dice: inout some RandomNumberGenerator) -> Next {
    guard !isOver(at: now) else {
      if state == .playing { state = .over }
      return .stop
    }
    guard state == .playing else { return .wait }
    let used = Set(said)
    var left = Things.of(topic).filter { !used.contains($0) }
    if left.isEmpty { left = Things.of(.mix).filter { !used.contains($0) } }
    let apart = left.filter { !Self.shareAWord($0, said.last) }
    guard let thing = Self.pick(apart.isEmpty ? left : apart, using: &dice) else {
      state = .over
      return .stop
    }
    said.append(thing)
    return .say(thing)
  }

  private static func pick(_ things: [String], using dice: inout some RandomNumberGenerator)
    -> String?
  {
    things.isEmpty ? nil : things[Int(dice.next(upperBound: UInt(things.count)))]
  }

  static func shareAWord(_ one: String, _ other: String?) -> Bool {
    guard let other else { return false }
    let small: Set<Substring> = ["a", "an", "of", "the", "and", "in", "on", "with", "by"]
    return !Set(one.split(separator: " ")).subtracting(small)
      .isDisjoint(with: other.split(separator: " "))
  }
}

public enum VoiceNumbers {
  /// The page says "This stops after 10 minutes."
  public static let playsFor: TimeInterval = 600
  /// From one thing to the next: long enough to picture it.
  public static let between: TimeInterval = 10
  /// A call nobody took, a timer, another app's sound. After anything longer it stays quiet.
  public static let shortBreak: TimeInterval = 60
}
