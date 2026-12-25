import CantSleepPages
import Foundation
import Promises

/// Says one thing after another until the rule says stop, or something stops it. Nothing starts it
/// again but "Play".
@MainActor public final class Speaker {
  private let mouth: any Mouth
  private let calendar: () -> Calendar
  private let now: () -> Date
  private let sleep: (TimeInterval) async -> Void
  private let alarm: (Date) -> Date?
  private var dice: Dice
  /// Goes up with every start and stop, so what was waiting knows it's been left behind.
  private var turn = 0
  private var isSpeaking = false

  public private(set) var listening: Listening?
  public private(set) var topic: VoiceTopic
  /// Called when `listening` or `topic` changes, so the pages can be told.
  public var changed: () -> Void = {}

  /// `alarm` gives the alarm that's next or ringing at a moment.
  public init(
    _ mouth: any Mouth, topic: VoiceTopic = .house,
    calendar: @escaping () -> Calendar, now: @escaping () -> Date,
    sleep: @escaping (TimeInterval) async -> Void, alarm: @escaping (Date) -> Date?,
    random: @escaping () -> UInt64
  ) {
    self.mouth = mouth
    self.topic = topic
    self.calendar = calendar
    self.now = now
    self.sleep = sleep
    self.alarm = alarm
    dice = Dice(roll: random)
  }

  /// False when the command is another part's.
  @discardableResult
  public func carryOut(_ command: OwnCommand) -> Bool {
    guard let command = command.read(as: VoiceCommand.self, for: VoiceCommand.part) else {
      return false
    }
    switch command {
    case .play: play()
    case .stop: hush()
    case .name(let chosen):
      topic = chosen
      changed()
    }
    return true
  }

  public func write(into own: inout OwnState) {
    own[.listening] = listening
    own.voiceTopic = topic
  }

  /// Stop, headphones pulled out, a call, the alarm: all the same.
  public func hush() {
    guard isSpeaking else { return }
    isSpeaking = false
    turn += 1
    listening?.stop()
    mouth.close()
    changed()
  }

  private func play() {
    guard !isSpeaking else { return }
    var new = Listening(topic, after: listening, at: now(), in: calendar())
    let opened = !alarmIsNear() && mouth.open()
    // Written down even when it can't start, so no page goes on offering "Stop".
    if !opened { new.stop() }
    listening = new
    changed()
    guard opened else { return }
    isSpeaking = true
    turn += 1
    let mine = turn
    Task { await talk(mine) }
    // Also when a word never finishes.
    Task {
      await sleep(VoiceNumbers.playsFor)
      if mine == turn { hush() }
    }
  }

  private func talk(_ mine: Int) async {
    var said = 0
    while mine == turn, !alarmIsNear(), var rule = listening {
      guard case .say(let thing) = rule.next(at: now(), using: &dice) else { break }
      listening = rule
      changed()
      await mouth.say(thing, loudness: Sound.loudness(of: said))
      said += 1
      guard mine == turn else { return }
      await sleep(VoiceNumbers.between)
    }
    if mine == turn { hush() }
  }

  private func alarmIsNear() -> Bool {
    let moment = now()
    guard let alarm = alarm(moment) else { return false }
    return alarm.timeIntervalSince(moment) <= Sound.quietBeforeAlarm
      && moment.timeIntervalSince(alarm) < Sound.alarmRings
  }
}

private struct Dice: RandomNumberGenerator {
  let roll: () -> UInt64
  func next() -> UInt64 { roll() }
}
