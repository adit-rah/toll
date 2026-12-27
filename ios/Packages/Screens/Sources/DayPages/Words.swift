import Foundation
import Promises
import Words

/// What the day's pages say. They tell hours, and never what anyone was doing.
struct DayWords: WordBook {
  let name: AppName
  var shared: SharedWords { SharedWords(name: name) }

  func noEvents(until time: TimeOfDay) -> Phrase {
    "No events until \(Format.time(time)).".phrase
  }
  var takeTen: Phrase { "Take 10\u{a0}minutes away from your phone?".phrase }
  var startTimer: Phrase { "Start a 10-minute timer".phrase }

  var putItDown: Phrase { "Put your phone down.".phrase }
  func rings(at time: TimeOfDay) -> Phrase {
    "It rings at \(Format.time(time)). Your apps aren’t locked.".phrase
  }
  var notLocked: Phrase { "Your apps aren’t locked.".phrase }
  /// What the alarm says as it rings.
  var tenAreUp: Phrase { "10\u{a0}minutes are up.".phrase }
  var endEarly: Phrase { "End early".phrase }

  var whichIsWork: Phrase { "Which calendar is work?".phrase }
  var countsHours: Phrase { "\(name) counts its hours. It never reads the titles.".phrase }

  var whereItWent: Phrase { "Where today went".phrase }
  var work: Phrase { "Work".phrase }
  var everythingElse: Phrase { "Everything else".phrase }
  var fromBoth: Phrase { "From your work calendar and your free time.".phrase }
  var fromFreeTime: Phrase { "From your free time.".phrase }
  var addFreeTime: Phrase { "Add free time tomorrow".phrase }

  func length(_ minutes: Int) -> Phrase { Format.length(minutes: minutes) }
  func hour(_ time: TimeOfDay) -> Phrase { Format.time(time, .short).phrase }

  var lines: [Line] {
    let late = TimeOfDay(12, 50)
    let headlines = [tenAreUp, noEvents(until: late), putItDown, whichIsWork, whereItWent]
    let texts = [takeTen, rings(at: late), notLocked, countsHours, fromBoth, fromFreeTime]
    let buttons = [startTimer, endEarly, addFreeTime, whichIsWork]
    let labels = [work, everythingElse, length(430), length(60), hour(late), hour(.init(7, 0))]
    return headlines.map { Line($0, .headline) } + texts.map { Line($0, .text) }
      + buttons.map { Line($0, .button) } + labels.map { Line($0, .label) }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
