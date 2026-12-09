import Foundation

/// Before bed's three small helpers, offered in the gap between the lock and bed (D80). Each ends
/// with putting the phone down; none is a task, and none is ever counted or shown back.
public enum Helper: String, Codable, Hashable, Sendable, CaseIterable {
  /// Tomorrow's list, on paper: one text sheet, nothing typed.
  case list
  /// A soft tone to breathe with, screen off.
  case breathe
  /// A word game to play in bed with the eyes closed.
  case words

  /// The log line a helper leaves, so the night record can say one was used (D62).
  public var cause: ReconcileCause {
    switch self {
    case .list: .helperList
    case .breathe: .helperBreathe
    case .words: .helperWords
    }
  }
}

extension ReconcileCause {
  /// The helper a log line says was opened, if any.
  public var helper: Helper? {
    switch self {
    case .helperList: .list
    case .helperBreathe: .breathe
    case .helperWords: .words
    default: nil
    }
  }
}

/// Settings › Before bed's part for the helpers (D80): on by default, and the breath's length.
public struct Helpers: Codable, Hashable, Sendable {
  public var on = true
  /// Nil until the person moves it: the config's length.
  public var breathMinutes: Int?
  /// Breathing without sound (D140): a slow swell felt in the hand each in-breath, with Dusk
  /// open, in place of the tone. Kept once chosen on the breathing page.
  public var silent = false

  public init(on: Bool = true, breathMinutes: Int? = nil, silent: Bool = false) {
    self.on = on
    self.breathMinutes = breathMinutes
    self.silent = silent
  }

  public func breath(_ config: TollConfig) -> Int {
    let range = config.helpers.breathRange
    return min(
      max(breathMinutes ?? config.helpers.breathMinutes, range.lowerBound), range.upperBound)
  }
}

/// The breathing tone's shape over time, pure so it can be tested (D80, D129): the breath fills
/// through each in-breath and empties through each out-breath, eased at both ends so the turns are
/// soft, and the tone's loudness follows it from a quiet floor to its top. It comes in at the start
/// and fades away over the last seconds.
public struct Breath: Equatable, Sendable {
  public var inhale: Double
  public var exhale: Double
  /// Seconds the tone plays, the fade included.
  public var length: Double
  public var fadeIn: Double
  public var fadeOut: Double
  public var loudnessFloor: Double

  public init(minutes: Int, config: TollConfig = .defaults) {
    let helpers = config.helpers
    inhale = helpers.inhaleSeconds
    exhale = helpers.exhaleSeconds
    length = Double(minutes) * 60
    fadeIn = helpers.fadeInSeconds
    fadeOut = helpers.fadeOutSeconds
    loudnessFloor = helpers.loudnessFloor
  }

  public var cycle: Double { inhale + exhale }
  public var perMinute: Double { 60 / cycle }

  /// How full the breath is: 0 at the bottom, 1 at the top.
  public func fill(at seconds: Double) -> Double {
    let t = seconds.truncatingRemainder(dividingBy: cycle)
    if t < inhale { return (1 - cos(.pi * t / inhale)) / 2 }
    return (1 + cos(.pi * (t - inhale) / exhale)) / 2
  }

  /// 0 to 1 of the tone's loudness: 0 before it starts and once it has ended.
  public func gain(at seconds: Double) -> Double {
    guard seconds >= 0, seconds < length else { return 0 }
    let breathing = loudnessFloor + (1 - loudnessFloor) * fill(at: seconds)
    return breathing * envelope(at: seconds)
  }

  /// The coming in and the fading away, 0 to 1, that the tone and the swells share.
  func envelope(at seconds: Double) -> Double {
    guard seconds >= 0, seconds < length else { return 0 }
    let coming = fadeIn > 0 ? min(1, seconds / fadeIn) : 1
    let going = fadeOut > 0 ? min(1, (length - seconds) / fadeOut) : 1
    return coming * going
  }

  /// Breathing without sound (D140): one slow swell felt in the hand through each in-breath,
  /// rising with the breath to its top, then nothing through the out-breath. The same breath and
  /// minutes as the tone; each swell's top follows the tone's coming in and fading away, so the
  /// first and the last are gentler. None starts past the end, and none runs over it.
  public struct Swell: Equatable, Sendable {
    /// Seconds from the start.
    public var start: Double
    public var length: Double
    /// 0 to 1 of the haptic's strength at the swell's top.
    public var peak: Double
  }

  public func swells(peak: Double) -> [Swell] {
    guard cycle > 0, inhale > 0 else { return [] }
    var result: [Swell] = []
    var start = 0.0
    while start + inhale <= length {
      let top = peak * envelope(at: start + inhale - 0.001)
      if top > 0 { result.append(Swell(start: start, length: inhale, peak: top)) }
      start += cycle
    }
    return result
  }

  /// A swell's rise as points from 0 to 1 of its length and of its top, the in-breath's own
  /// easing (`fill`), for the haptic's intensity curve.
  public func swellCurve(points: Int) -> [(time: Double, value: Double)] {
    guard points > 1 else { return [(0, 0), (1, 1)] }
    return (0..<points).map { index in
      let time = Double(index) / Double(points - 1)
      return (time, fill(at: time * inhale * 0.999_999))
    }
  }
}

/// The breathing tone's notes (D129): each of the config's notes and its slightly sharp double.
/// Their weights add up to 1, so the chord's peak, even with every voice in step, is never past
/// the loudness it's played at.
public struct Chord: Equatable, Sendable {
  public struct Voice: Equatable, Sendable {
    public var hertz: Double
    public var weight: Double
  }

  public var voices: [Voice]

  public init(_ helpers: TollConfig.Helpers = TollConfig.defaults.helpers) {
    let notes = zip(helpers.chordHz, helpers.chordWeights).filter { $0.0 > 0 && $0.1 > 0 }
    let total = notes.reduce(0) { $0 + 2 * $1.1 }
    voices = notes.flatMap { hertz, weight in
      [
        Voice(hertz: hertz, weight: weight / total),
        Voice(hertz: hertz * helpers.chordDetune, weight: weight / total),
      ]
    }
  }
}
