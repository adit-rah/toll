import CantSleepPages
import Foundation
import Promises

/// Says one thing after another until the rule says stop, or something stops it. After a short
/// interruption it goes on by itself. After anything else, only "Play" starts it again.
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
  /// Where the last word was heard. It never goes from headphones to the room by itself.
  private var wasAloud = true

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

  /// Stop, headphones taken out, the end of the 10 minutes: all the same.
  public func hush() {
    guard isSpeaking || listening?.hasTimeLeft(at: now()) == true else { return }
    isSpeaking = false
    turn += 1
    listening?.stop()
    mouth.close()
    changed()
  }

  /// What was chosen on another day, where nobody is told because everyone knows.
  public func take(_ topic: VoiceTopic) { self.topic = topic }

  /// Everything is being deleted: nothing that was heard or chosen is left. Nobody is told, because the
  /// pages are read again once it's over.
  public func forget() {
    if isSpeaking || listening?.hasTimeLeft(at: now()) == true { mouth.close() }
    isSpeaking = false
    turn += 1
    listening = nil
    topic = .house
  }

  /// A call, a timer or another app's sound has the speaker.
  public func interrupted() {
    guard isSpeaking else { return }
    isSpeaking = false
    turn += 1
    listening?.interrupted(at: now())
    mouth.pause()
    changed()
    let mine = turn
    Task {
      await sleep(VoiceNumbers.shortBreak)
      if mine == turn { stayQuiet() }
    }
  }

  /// The speaker is free again. `mayGoOn` is what iPhone says about it.
  public func resumed(mayGoOn: Bool) {
    guard !isSpeaking, var rule = listening, rule.mayGoOn(at: now()) else { return }
    guard mayGoOn, !alarmIsNear(), mouth.open() else { return stayQuiet() }
    // The headphones went while something else was playing.
    if mouth.isAloud, !wasAloud { return hush() }
    rule.resumed(at: now(), goesOn: true)
    listening = rule
    changed()
    start(rule)
  }

  private func stayQuiet() {
    turn += 1
    listening?.resumed(at: now(), goesOn: false)
    mouth.close()
    changed()
  }

  private func play() {
    guard !isSpeaking else { return }
    var new = Listening(topic, after: listening, at: now(), in: calendar())
    guard !alarmIsNear(), mouth.open() else {
      if listening?.hasTimeLeft(at: now()) == true { return stayQuiet() }
      // Written down even when it can't start, so no page goes on offering "Stop".
      new.stop()
      listening = new
      return changed()
    }
    listening = new
    changed()
    start(new)
  }

  private func start(_ rule: Listening) {
    isSpeaking = true
    turn += 1
    wasAloud = mouth.isAloud
    let mine = turn
    Task { await talk(mine) }
    // Also when a word never finishes.
    let left = rule.ends.timeIntervalSince(now())
    Task {
      await sleep(left)
      if mine == turn { hush() }
    }
  }

  private func talk(_ mine: Int) async {
    var said = 0
    while mine == turn, !alarmIsNear(), var rule = listening {
      guard case .say(let thing) = rule.next(at: now(), using: &dice) else { break }
      listening = rule
      changed()
      wasAloud = mouth.isAloud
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
