import Foundation
import Promises
import Words

/// The words of each are the picture's own.
extension DemoPages {
  private static var shared: SharedWords { SharedWords() }

  private static func line(_ id: String, _ time: String, _ name: String, _ detail: String? = nil)
    -> Row
  {
    Row(id, time: say(time), say(name), detail: detail.map(say))
  }

  static func home(_ id: PageID) -> Page {
    Page(
      id, .home,
      parts: [
        .bigTime(
          above: shared.appsLockAt, value: say("11:10 pm"), below: say("Until 7:00 am"),
          locked: false, opens: "tonight"),
        .heading(shared.comingUp),
        .rows([
          line("free", "9:30 pm", "Free time", "Until 10:30 pm"),
          line("dim", "10:40 pm", "Dim the lights"),
          line("tasks", "10:50 pm", "Write tomorrow’s tasks"),
          line("apps", "11:10 pm", "6 apps lock"),
        ]),
      ],
      main: PageButton(
        "lock", Phrase("Lock apps now", spoken: "Lock apps now. They unlock at 7:00 am."), .main),
      tab: .tonight)
  }

  static func locked(_ id: PageID) -> Page {
    Page(
      id, .home,
      parts: [
        .bigTime(
          above: shared.appsLockedUntil, value: say("7:00 am"), below: shared.callsStillWork,
          locked: true, opens: nil),
        .choices(
          id: "night",
          [
            Choice("sleep-help", shared.iCantSleep, detail: shared.seeWhatCanHelp),
            Choice(
              "unlock", shared.unlockMyApps, detail: say("Now if urgent, or in 1 minute")),
          ], chosen: [], many: false),
      ], tab: .tonight)
  }

  static func question(_ id: PageID) -> Page {
    Page(
      id, .above, wayOut: .back, step: say("3 of 8"),
      title: say("How often do you have trouble sleeping?"),
      parts: [
        .choices(
          id: "often",
          [
            Choice("often", say("3 or more nights a week, for months")),
            Choice("less", say("Less than that")),
            Choice("unsure", say("I’m not sure")),
          ], chosen: [], many: false)
      ])
  }

  static func keeps(_ id: PageID, _ state: State) -> Page {
    let answers = [
      ("track", "I lose track of time on my phone"), ("free", "It’s my only free time"),
      ("thinking", "I can’t stop thinking"), ("late", "I’m not sleepy until late"),
      ("trouble", "I have trouble sleeping"), ("changes", "My schedule changes"),
    ]
    return Page(
      id, .list, wayOut: .back, step: say("3 of 8"), title: say("What keeps you up?"),
      lead: say("Choose all that apply."),
      parts: [
        .choices(
          id: "keeps", answers.map { Choice($0.0, say($0.1)) }, chosen: state.chosen, many: true)
      ],
      main: PageButton("continue", shared.continueOn, .main),
      others: [PageButton("lock-only", say("Lock my apps, nothing else"))])
  }

  static func plan(_ id: PageID) -> Page {
    func toggle(_ id: String, _ time: String, _ name: String, _ why: String) -> Row {
      Row(id, time: say(time), say(name), detail: say(why), end: .toggle(true))
    }
    return Page(
      id, .list, wayOut: .back, step: say("6 of 8"), title: say("Here’s your plan."),
      parts: [
        .card(
          Card(
            label: say("6 apps lock"), title: say("11:10 pm to 7:00 am"),
            detail: say("You can still unlock them at night."), locked: true)),
        .heading(say("Around it")),
        .rows([
          toggle("out", "7:30 am", "Go outside", "Soon after you wake up"),
          toggle("free", "9:30 pm", "Free time", "Your only free time"),
          toggle("dim", "10:40 pm", "Dim the lights", "30 minutes before the lock"),
          toggle("remind", "11:00 pm", "Reminder", "You lose track of time"),
        ]),
      ],
      main: PageButton("start", say("Start tonight"), .main),
      others: [PageButton("how", shared.howSleepWorks)])
  }

  static func yourPlan(_ id: PageID) -> Page {
    let lines = [
      ("7:00 am", "Wake up"), ("7:30 am", "Go outside for 10 minutes"),
      ("2:50 pm", "Last coffee"), ("10:40 pm", "Dim the lights"), ("11:10 pm", "6 apps lock"),
      ("11:40 pm", "You usually fall asleep"),
    ]
    return Page(
      id, .list, wayOut: .back, title: shared.yourPlan,
      parts: [
        .rows(lines.map { Row($0.0, time: say($0.0), say($0.1), end: .nothing(nil)) })
      ])
  }

  static func friends(_ id: PageID) -> Page {
    func tile(_ name: String, _ there: String, _ window: FriendWindow) -> FriendTile {
      var bytes = Array(name.utf8.prefix(16))
      bytes += Array(repeating: 0, count: 16 - bytes.count)
      let tag = bytes.withUnsafeBytes { UUID(uuid: $0.load(as: uuid_t.self)) }
      return FriendTile(id: tag, window: window, name: say(name), detail: say(there))
    }
    func window(
      _ id: String, _ shape: WindowLook.Shape, _ frame: WindowLook.Frame, _ hour: FriendWindow.Hour
    ) -> FriendWindow {
      FriendWindow(
        look: WindowLook(window: WindowID(rawValue: id), shape: shape, frame: frame), hour: hour,
        lightIsOn: true)
    }
    return Page(
      id, .list, title: shared.friends, corner: PageButton("invite", say("Invite")),
      parts: [
        .rows([
          Row(
            "mine", shared.yourWindow, detail: shared.rooftops,
            mark: .window(window("roofs", .panes, .white, .evening)))
        ]),
        .friendWindows([
          tile("Sam", "Evening there", window("sea", .arch, .white, .evening)),
          tile("Noor", "Night there", window("rain", .panes, .night, .night)),
          tile("Leo", "Evening there", window("train", .round, .blue, .evening)),
          tile("Maya", "Daytime there", window("lake", .plain, .wood, .day)),
        ]),
      ], tab: .friends)
  }

  static func cantSleep(_ id: PageID) -> Page {
    Page(
      id, .whole, wayOut: .close, title: shared.canSleepQuestion,
      lead: say("Get up for a while. Go back to bed when you’re sleepy."),
      others: [
        PageButton("up", say("What to do when I’m up"), .outline),
        PageButton("listen", say("Play something to listen to"), .outline),
        PageButton("help", shared.callOrTextForHelp, .outline),
      ], light: .awakeAtNight)
  }

  static func unlock(_ id: PageID) -> Page {
    Page(
      id, .list, wayOut: .close, title: say("What do you need?"),
      parts: [
        .choices(
          id: "need",
          [
            Choice("urgent", shared.itsUrgent, detail: say("Unlocks now")),
            Choice("five", say("5 minutes"), detail: say("Unlocks after 1 minute")),
            Choice("awake", shared.iCantSleep, detail: shared.seeWhatCanHelp),
          ], chosen: [], many: false)
      ],
      main: PageButton("keep", shared.keepThemLocked, .main))
  }

  static func settings(_ id: PageID) -> Page {
    func row(_ name: Phrase, _ value: String? = nil) -> Row {
      Row(name.text, name, end: .opens(value.map(say)))
    }
    return Page(
      id, .list, title: shared.settings,
      parts: [
        .rows([
          row(say("Locked apps"), "Night, Study"),
          row(say("Sleep times"), "11:40 pm to 7:00 am"), row(shared.freeTime, "9:30 pm"),
          row(say("Something’s changed")), row(shared.pauseTheApp),
        ]),
        .rows([
          row(say("Window"), "Rooftops"), row(say("Friends and goodnights")),
          row(say("Edit home screen")), row(say("Notifications and questions")),
        ]),
        .rows([
          row(shared.helpWithSleep), row(say("What \(AppName.current) can use")),
          row(say("What \(AppName.current) has worked out")),
          row(say("About \(AppName.current)")),
        ]),
      ], tab: .settings)
  }
}
