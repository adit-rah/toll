import Foundation

extension Copy {
  /// Before bed's three helpers, in the gap between the lock and bed (D80). Plain and short; each
  /// ends with the phone down. Never a task, never counted.
  public enum Helpers {
    /// Tonight's quiet capsule, beside the pauses, only in the gap.
    public static let capsule = "Before sleep"
    public static let capsuleHint = "A list on paper, slow breathing or a word game"

    /// The one card that introduces the capsule; the minutes are those left until bed.
    public static func card(minutes: Int) -> String {
      minutes == 1 ? "Something for the next minute?" : "Something for the next \(minutes) minutes?"
    }
    public static let cardDetail = "A list on paper, slow breathing or a word game."
    public static let showMe = "Show me"

    /// The sheet's choices.
    public static let sheetTitle = "Before sleep"
    public static let sheetBody = "Pick one. Each ends with the phone down."
    public static let list = "Write tomorrow's list"
    public static let listDetail = "On paper, about five minutes"
    public static func breathe(minutes: Int) -> String {
      minutes == 1 ? "Breathe for 1 minute" : "Breathe for \(minutes) minutes"
    }
    public static let breatheDetail = "A soft tone, with the screen off"
    /// Breathing without sound (D140): the choice's line once it's chosen.
    public static let breatheSilentDetail = "Vibration only, with Dusk open"
    public static let words = "Try this in bed"
    public static let wordsDetail = "A word game, eyes closed"

    /// Each choice's page.
    public static let listTitle = "Tomorrow's list, on paper"
    public static let listBody =
      "Five minutes. Everything you need to do in the next few days, as specific as you can. Then put the phone down."
    public static let breatheBody =
      "Lock your phone and put it down. Breathe in as the tone gets louder, out as it gets softer."
    public static func toneUntil(_ time: String) -> String { "The tone ends at \(time)" }
    public static let stopTone = "Stop the tone"
    /// Breathing without sound (D140): a slow swell in the hand each in-breath, while Dusk is
    /// open; the page's link switches between the two, and the choice is kept.
    public static let breatheSilentBody =
      "Keep Dusk open and rest the phone face down on you. Breathe in as the vibration builds, out when it stops."
    public static func feltUntil(_ time: String) -> String { "The vibration ends at \(time)" }
    public static let stopFelt = "Stop"
    public static let withoutSound = "Without sound"
    public static let withTone = "Use the tone"
    public static let wordsBody =
      "Pick a word, like “candle”. Take its first letter and picture things that start with it: a cat, a cup, a canoe. When they run out, move to the next letter."
    public static let wordsEnd = "Put the phone down and try it with your eyes closed."
    public static let done = "Done"
    public static let somethingElse = "Something else"

    /// After bed until wake (D138), for someone lying awake: the same quiet capsule and sheet,
    /// led by Sleep help's advice to get up for a while (D134).
    public static let inBedCapsule = "Lying awake?"
    public static let inBedCapsuleHint =
      "What to do if you've been awake a while, and a list on paper, slow breathing or a word game"
    public static let inBedTitle = "Lying awake?"
    public static let inBedAdvice =
      "If it's been a while, get up and do something quiet in dim light. Go back to bed when you feel sleepy."
    public static let inBedBody = "Or pick one here. Each ends with the phone down."

    /// Settings › Before bed, under the gap.
    public static let setting = "Something to do before sleep"
    public static let settingDetail =
      "On Tonight after apps lock and through the night: a list on paper, slow breathing or a word game."
    public static func breathLength(_ minutes: Int, silent: Bool = false) -> String {
      silent ? "Breathing, without sound · \(minutes) min" : "Breathing tone · \(minutes) min"
    }
  }
}
