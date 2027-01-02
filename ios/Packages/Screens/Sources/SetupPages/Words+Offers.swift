import Promises
import Words

extension SetupWords {
  var whatShouldItDo: Phrase { "What should \(name) do for you?".phrase }
  var allOptional: Phrase { "All of these are optional.".phrase }
  var turnOn: Phrase { "Turn on".phrase }
  var isOn: Phrase { "On".phrase }

  func name(of offer: Offer) -> Phrase {
    switch offer {
    case .reminder: "Remind me before apps lock".phrase
    case .alarm: "Wake me up with an alarm".phrase
    case .earlyMornings: "Plan for early mornings".phrase
    case .lastNight: "Show how long I slept".phrase
    }
  }

  /// One line beside "Turn on", so that nothing moves when that becomes "On". `time` is nil where nights
  /// differ.
  func reminds(at time: TimeOfDay?, before minutes: Int) -> Phrase {
    let at = time.map { "At \(Format.time($0)), " } ?? ""
    return Phrase(
      "\(at)\(minutes)\u{a0}min before", spoken: "\(at)\(Format.minutes(minutes)) before")
  }
  func wakes(at time: TimeOfDay, weekend: TimeOfDay?) -> Phrase {
    let more = weekend.map { ", \(Format.time($0)) on weekends" } ?? ""
    return "At \(Format.time(time))\(more)".phrase
  }
  var fromYourCalendar: Phrase { "Uses start times in your calendar".phrase }
  var eachMorning: Phrase { "Each morning, from Apple Health".phrase }
  var allowInSettings: Phrase { "You can allow it in Settings".phrase }
  var alarmNotSet: Phrase { "iPhone didn’t set this one.".phrase }

  var offerLines: [Line] {
    [Line(whatShouldItDo, .headline), Line(allOptional, .text), Line(turnOn, .button)]
      + ([isOn, fromYourCalendar, eachMorning, allowInSettings, reminds(at: nil, before: 10)]
      + Offer.allCases.map(name(of:))
      + Self.someTimes.flatMap {
        [reminds(at: $0, before: 10), wakes(at: $0, weekend: nil), wakes(at: $0, weekend: $0)]
      }).map { Line($0, .label) } + [Line(alarmNotSet, .text)]
  }
}
