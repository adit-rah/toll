import Foundation
import Promises

/// "Play something to listen to", from the tap to the last word. Whatever speaks keeps this, asks it for
/// each next thing, and tells it when a call begins and ends. It decides everything else.
public struct Listening: Codable, Sendable, Equatable {
  public private(set) var topic: VoiceTopic
  /// What has been said this night, in order. Playing again the same night goes on from here.
  public private(set) var said: [String] = []
  private var night: Night
  /// How long it had played when it was last interrupted.
  private var played: TimeInterval = 0
  private var state: State

  private enum State: Codable, Sendable, Equatable {
    case playing(since: Date)
    case interrupted(at: Date)
    case over
  }

  public enum Next: Sendable, Equatable {
    /// Say this, and ask again after `VoiceNumbers.between`.
    case say(String)
    /// A call is on. Ask again when it's over.
    case wait
    case stop
  }

  /// `before` is what was kept from the last time, if anything was.
  public init(
    _ topic: VoiceTopic, after before: Listening? = nil, at now: Date, in calendar: Calendar
  ) {
    self.topic = topic
    night = Night(containing: now, in: calendar)
    state = .playing(since: now)
    if let before, before.night == night { said = before.said }
  }

  public mutating func interrupted(at now: Date) {
    guard case .playing = state else { return }
    played = playedFor(at: now)
    state = .interrupted(at: now)
  }

  /// After a long call it stays quiet: nobody expects a voice then.
  public mutating func resumed(at now: Date) {
    guard case .interrupted = state else { return }
    state = isOver(at: now) ? .over : .playing(since: now)
  }

  public mutating func stop() { state = .over }

  public func isOver(at now: Date) -> Bool {
    switch state {
    case .over: true
    case .playing: playedFor(at: now) >= VoiceNumbers.playsFor
    case .interrupted(let at): now.timeIntervalSince(at) >= VoiceNumbers.longestCall
    }
  }

  /// What to say now. Never the same thing twice in a night, and nothing that shares a word with the
  /// one before, so no two seem to belong together.
  public mutating func next(at now: Date, using dice: inout some RandomNumberGenerator) -> Next {
    if isOver(at: now) {
      state = .over
      return .stop
    }
    if case .interrupted = state { return .wait }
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

  private func playedFor(at now: Date) -> TimeInterval {
    guard case .playing(let since) = state else { return played }
    return played + max(0, now.timeIntervalSince(since))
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
  /// The page says "This stops after 10 minutes." The time of a call isn't counted.
  public static let playsFor: TimeInterval = 600
  /// From one thing to the next: long enough to picture it.
  public static let between: TimeInterval = 10
  /// After a call this long, it doesn't start again.
  public static let longestCall: TimeInterval = 600
}
