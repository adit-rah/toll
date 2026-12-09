import Foundation

extension Copy {
  /// Dawn (D123): plain facts about the screen, the battery and the night. It's a light, not a
  /// promise about sleep; nothing about waking well. It isn't an alarm either, so the offer, the
  /// start sheet and Settings › Dawn say it makes no sound (D134).
  public enum Dawn {
    /// Tonight's band offer, once a night has ended, and its answer once.
    public static let card = "Wake to light?"
    public static func cardDetail(minutes: Int, end: String) -> String {
      "Leave Dusk open on the charger. The screen stays dark, then brightens over the \(minutes) minutes before \(end). It makes no sound, so keep your alarm set."
    }
    public static let isOn = "Dawn is on"
    public static let isOnDetail = "Tap Start dawn at night."

    /// Tonight's quiet capsule, during the night's hours.
    public static let start = "Start dawn"
    public static let startHint = "Keeps the screen dark, then brightens it before the night ends"

    /// The start sheet.
    public static func sheetTitle(_ dawn: String) -> String { "Dawn at \(dawn)" }
    public static func sheetDetail(end: String) -> String {
      "Dark until then, full light by \(end)."
    }
    public static func sheetStarted(_ dawn: String) -> String { "Dawn started at \(dawn)" }
    public static func sheetStartedDetail(end: String) -> String { "Full light by \(end)." }
    public static let charging = "Charging"
    public static func notCharging(_ percent: Int?) -> String {
      percent.map { "Not charging\(middleDot)\($0)%" } ?? "Not charging"
    }
    public static func plugIn(_ percent: Int?) -> String {
      percent.map { "Plug in to start\(middleDot)\($0)%" } ?? "Plug in to start"
    }
    public static let staysOpen =
      "Leave the phone facing you. It won't lock by itself while Dawn is on screen."
    public static let noSound = "Dawn makes no sound. Keep your own alarm set."
    /// Only if they use it: Dusk can't tell whether a Focus is on (D134).
    public static let focus =
      "If you use Sleep Focus, other apps' notifications stay off the screen."
    public static let go = "Start"
    public static let notNow = Home.notNow

    /// The Dawn screen, after a tap.
    public static func dawnAt(_ time: String) -> String { "Dawn at \(time)" }
    public static func fullBy(_ time: String) -> String { "Full light by \(time)" }
    public static func lockedUntil(_ time: String) -> String { "Apps locked until \(time)" }
    public static let holdToLeave = "Hold to leave"
    public static func leavingIn(_ seconds: Int) -> String { "Leaving in \(seconds)" }
    public static let done = "Done"
    /// VoiceOver's way out, and its confirmation.
    public static let leave = "Leave dawn"
    public static let leaveQuestion = "Leave dawn?"
    public static let leaveDetail = "The screen goes back to Tonight. Apps stay locked."
    public static let leaveConfirm = "Leave"
    public static let stay = "Stay"
    public static let spokenDark = "Dawn. The screen is dark."
    public static let spokenRising = "Dawn. The screen is brightening."
    public static let spokenMorning = "Dawn. Full light."
    public static let tapHint = "Shows the time"

    /// Settings › Dawn.
    public static let row = "Dawn"
    public static let rowOn = "On"
    public static let rowOff = "Off"
    public static let rowLCD = "Not on this iPhone"
    public static func about(minutes: Int) -> String {
      "Dusk left open on the charger keeps the screen dark, then brightens it over the \(minutes) minutes before the night ends."
    }
    public static let toggle = "Dawn"
    public static let toggleDetail = "Start dawn shows on Tonight at night"
    public static let remind = "Remind me at bed"
    public static func remindDetail(_ bed: String) -> String { "A notification at \(bed)" }
    public static let remindDenied = "Notifications are off for Dusk in iOS Settings"
    public static let seeIt = "See it"
    public static func seeItDetail(seconds: Int) -> String { "The rise in \(seconds) seconds" }
    public static let plugInNote =
      "Dusk stays open all night, so plug in your phone and leave it facing you. It won't lock by itself while Dawn is on screen. Dawn makes no sound, so keep your own alarm set."
    public static let lcd = "This iPhone's screen can't go fully dark, so Dawn is off."

    /// The reminder at bed.
    public static func reminderTitle(_ bed: String) -> String { "Bed at \(bed)" }
    public static let reminderBody = "Start dawn and leave Dusk open on the charger."

    /// Last night's card, when Dawn stopped before the morning.
    public static func stopped(at time: String, _ stop: DawnRun.Stop) -> String {
      "Dawn stopped at \(time): " + reason(stop)
    }
    public static func reason(_ stop: DawnRun.Stop) -> String {
      switch stop {
      case .closed: "Dusk was closed"
      case .battery:
        "the battery was at \(Int((TollConfig.defaults.dawn.stopBattery * 100).rounded()))%"
      case .heat: "the phone was too hot"
      case .ended, .left: "you left it"
      }
    }
    /// On the Dawn screen, once the battery or the heat stopped it: the screen locks as usual.
    public static func stoppedNow(_ stop: DawnRun.Stop) -> String {
      switch stop {
      case .battery:
        "Dawn stopped: the battery is at \(Int((TollConfig.defaults.dawn.stopBattery * 100).rounded()))%"
      case .heat: "Dawn stopped: the phone is too hot"
      case .ended, .left, .closed: "Dawn stopped"
      }
    }
  }
}
