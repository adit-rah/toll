import Foundation

extension Copy {
  /// Personal timing (D65, D66, #171): offered once after the first week, in plain words, with
  /// what it does, what it never does, and where it's turned off. Its claims go no further than
  /// the model's: it tries a start, compares, and learns.
  public enum Timing {
    /// Tonight's card, the one-time flow's.
    public static let cardTitle = "Learn what helps your sleep"
    public static func cardDetail(_ minutes: Int) -> String {
      "Some weeks, apps could lock up to \(minutes) min earlier or later. \(slow)."
    }
    public static let cardAction = "See how"

    /// Its sheet.
    public static let title = "Learn what helps your sleep"
    public static let line =
      "Some weeks \(name) locks apps a little earlier or later, then compares your sleep in Apple Health. The data stays on this phone."
    public static func moves(_ minutes: Int) -> String {
      "Some weeks, apps lock up to \(minutes) min earlier or later"
    }
    public static let movesDetail = "One start for the whole week, Monday to Sunday"
    public static let wake = "Your wake-up time never moves"
    public static let wakeDetail = "Apps open again at the same time"
    public static func limits(_ minutes: Int) -> String {
      "Never more than \(minutes) min before sleep"
    }
    public static let limitsDetail = "And never after you fall asleep"
    /// Said before it's on (D135): an answer takes weeks of nights, and may never come.
    public static let slow = "It's slow, and may find nothing"
    public static func slowDetail(_ nights: Int) -> String {
      "Nothing shows before \(nights) nights of sleep from Apple Health"
    }
    public static let off = "Turn it off any time"
    public static let offDetail = "In Settings › Sleep"
    public static let turnOn = "Turn on"
    public static let keep = "Keep my own time"

    /// Settings › Sleep's switch.
    public static let row = "Learn what helps your sleep"
    public static func rowDetail(_ minutes: Int) -> String {
      "Some weeks, up to \(minutes) min earlier or later. \(slow)."
    }
    public static let rowNeedsHealth = "Needs your sleep from Apple Health"
    /// Health chosen, but too few recent nights of sleep for the model to learn from (D135).
    public static func rowNeedsSleep(_ nights: Int, days: Int) -> String {
      "Needs sleep in Apple Health on \(nights) of the last \(days) nights. A watch adds it."
    }
    public static func thisWeek(_ offset: Int) -> String {
      offset == 0 ? "This week: your own time" : "This week: \(moved(offset))"
    }

    /// Tonight, under the lock's time, in one line at the default size.
    public static func held(_ offset: Int) -> String {
      "\(moved(offset)) this week, to learn what helps"
    }
    public static func heldSpoken(_ offset: Int) -> String {
      "\(abs(offset)) minutes \(offset < 0 ? "earlier" : "later") this week, to learn what helps your sleep"
    }
    /// A settled week (D66, #182): the start is the one the insight supports, and the line points
    /// to it by the name of its place on Your sleep. No minutes here, so it never reads as a promise
    /// for tonight.
    public static func heldFound(_ offset: Int) -> String {
      "\(moved(offset)) this week, from what \(name) found"
    }
    public static func heldFoundSpoken(_ offset: Int) -> String {
      "\(abs(offset)) minutes \(offset < 0 ? "earlier" : "later") this week, from what \(name) found. It's on \(Tabs.sleep)."
    }

    /// The week's card and Settings › Sleep (D135): why this week's lock moved, against the time
    /// the person would have without it.
    public static func weekReason(_ offset: Int, found: Bool) -> String {
      let why = found ? "from what \(name) found" : "to learn what helps"
      return "\(moved(offset)) than your own time, \(why)"
    }

    /// Your sleep's insight (#189, D138): a finding about the weeks compared, not a cause. The way
    /// leads; the sentence holds the model's range, never one exact number; Apple Health is named as
    /// the measure.
    public static let foundTitle = "What \(name) found"
    public static func foundValue(sooner: Bool) -> String {
      "Asleep \(sooner ? "sooner" : "later")"
    }
    public static func foundLine(sooner: Bool, earlier: Int, low: Int, high: Int) -> String {
      "In weeks when apps locked \(earlier) min earlier, you fell asleep \(range(low, high)) min \(sooner ? "sooner" : "later")."
    }
    public static func foundDetail(nights: Int) -> String {
      "From \(nights) nights of sleep in Apple Health"
    }
    public static func foundSpoken(
      sooner: Bool, earlier: Int, low: Int, high: Int, nights: Int
    ) -> String {
      let way = sooner ? "sooner" : "later"
      return
        "Asleep \(way). In weeks when apps locked \(earlier) minutes earlier, you fell asleep \(range(low, high)) minutes \(way). From \(nights) nights of sleep in Apple Health."
    }
    static func range(_ low: Int, _ high: Int) -> String {
      low == high ? "\(low)" : "\(low) to \(high)"
    }
    /// With personal timing on and nothing found. It may find nothing, so it promises nothing;
    /// past the nights the model needs, it says nothing clear showed rather than "still learning".
    public static func learning(nights: Int?, enough: Int) -> String {
      let nights = nights ?? 0
      if nights >= enough {
        return
          "Nothing clear yet from \(nights) nights of sleep in Apple Health. \(name) keeps comparing, and anything it finds shows here."
      }
      let so =
        switch nights {
        case 0: ""
        case 1: ", from 1 night of sleep in Apple Health so far"
        case let n: ", from \(n) nights of sleep in Apple Health so far"
        }
      return "\(name) is still learning what helps your sleep\(so). Anything it finds shows here."
    }

    static func moved(_ offset: Int) -> String {
      "\(abs(offset)) min \(offset < 0 ? "earlier" : "later")"
    }
  }
}
