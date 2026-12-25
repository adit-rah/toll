import Foundation
import Promises
import Words

/// Pages that between them show every part, as on the Parts picture.
extension DemoPages {
  static func parts1(_ id: PageID) -> Page {
    Page(
      id, .list, wayOut: .back, title: say("Parts"),
      parts: [
        .rows([Row("apps", say("Apps"), end: .opens(say("6")))]),
        .choices(
          id: "one",
          [
            Choice(
              "before", say("30 minutes before sleep"), detail: say("Moves with your sleep"))
          ], chosen: ["before"], many: false),
        .card(Card(title: say("Tomorrow"), detail: say("Email Priya about the deck"))),
        .bigTime(
          above: say("Apps lock at"), value: say("11:10 pm"),
          below: say("30 minutes before sleep"), locked: false, opens: nil),
        .steppers([
          Stepper(
            "asleep", say("Fall asleep"), say("11:30 pm"), less: say("Earlier"),
            more: say("Later"), canLess: false, why: say("That’s as early as it goes."))
        ]),
      ],
      main: PageButton("lock", say("Lock apps now"), .main),
      others: [
        PageButton("second", say("Lock apps now"), .outline),
        PageButton("skip", say("Skip for now")),
      ])
  }

  static func parts2(_ id: PageID, _ now: Snapshot) -> Page {
    let nights = [(690, 1_120), (700, 1_130), (675, 1_110), (710, 1_140)]
    let dots = [660, 650, 670, 780, 765, 640, 645]
    let days = ["M", "T", "W", "T", "F", "S", "S"]
    return Page(
      id, .list, wayOut: .close, title: say("Charts and bars"),
      parts: [
        .chart(
          Chart(
            .nights,
            marks: nights.enumerated().map {
              Chart.Mark(nil, from: $1.0, to: $1.1, second: $0 == 3)
            },
            lines: [.init(at: 700, say("11:40 pm")), .init(at: 1_125, say("7:00 am"))],
            spoken: say("Four nights, from about 11:40 pm to 7:00 am."))),
        .chart(
          Chart(
            .dots,
            marks: dots.enumerated().map {
              Chart.Mark(say(days[$0]), from: $1, second: $0 > 4)
            },
            lines: [
              .init(at: 660, say("11 pm")), .init(at: 720, say("midnight")),
              .init(at: 780, say("1 am")),
            ], spoken: say("You fell asleep around 11:42 pm this week."))),
        .dayBar(
          [
            DaySlice(.work, minutes: 430, label: say("Work")), DaySlice(.other, minutes: 120),
            DaySlice(.free, minutes: 95), DaySlice(.other, minutes: 195),
          ], from: say("7 am"), to: say("9 pm")),
        .rows([
          Row("work", say("Work"), end: .nothing(say("7 h 10 min")), mark: .slice(.work)),
          Row("free", say("Free time"), end: .nothing(say("1 h 35 min")), mark: .slice(.free)),
        ]),
        .timeBar(
          TimeBar(
            from: now.now, to: now.now.addingTimeInterval(5 * 3_600),
            piece: DateInterval(start: now.now.addingTimeInterval(11_000), duration: 3_600),
            label: say("Free"), lock: now.now.addingTimeInterval(17_400),
            marks: [say("7 pm"), say("9 pm"), say("midnight")])),
      ])
  }

  static func parts3(_ id: PageID, _ now: Snapshot) -> Page {
    Page(
      id, .list, wayOut: .back, title: say("Words and fields"),
      parts: [
        .warning(say("If you feel sleepy, don’t drive.")),
        .words(say("A rough time is fine. You can change it later.")),
        .note(say("Apps will lock at 11:00 pm, 30 minutes before.")),
        .field(
          id: "task", value: "Email Priya about the deck", prompt: say("Your tasks"),
          spoken: true),
        .countdown(say("Your apps unlock soon."), until: now.now.addingTimeInterval(38)),
        .undo(id: "undo", say("Undo"), until: now.now.addingTimeInterval(600)),
        .appNames(shown: 4, more: say("and 2 more")),
        .segments(
          id: "hour",
          [
            Choice("6", say("6 pm")), Choice("10", say("10 pm")), Choice("locked", say("Locked")),
            Choice("7", say("7 am")),
          ], chosen: "10"),
        .dragToLock(
          id: "drag", before: say("Swipe the light down, or tap the button."),
          past: say("Let go to lock.")),
      ],
      main: PageButton("lock", say("Lock apps now"), .main))
  }

  static func parts4(_ id: PageID, _ now: Snapshot) -> Page {
    let friend = FriendWindow(
      look: WindowLook(window: .openSea, shape: .arch, frame: .white), hour: .evening,
      lightIsOn: true)
    return Page(
      id, .list, wayOut: .back, title: say("Windows"),
      parts: [
        .windows(
          id: "shop",
          [
            WindowChoice(.rooftops, say("Rooftops"), detail: say("In use")),
            WindowChoice(.openSea, say("Open sea"), detail: say("Free")),
            WindowChoice(.plainSky, say("Plain sky"), detail: say("Free")),
          ], chosen: .rooftops),
        .framed([friend, friend]),
        .preview(.rooftops, moves: true),
      ])
  }

  static func parts5(_ id: PageID, _ now: Snapshot) -> Page {
    let message = Message(
      id: "tasks", rank: .night, title: say("Write tomorrow’s tasks?"),
      detail: say("You’ll see them at 7:00 am."),
      buttons: [
        .init(say("Write them"), .open(.tonight)), .init(say("Not tonight"), .open(.tonight)),
      ], shows: DateInterval(start: now.now, duration: 60))
    return Page(
      id, .list, wayOut: .close, title: say("Widget and cards"),
      parts: [
        .widget(message, wide: true),
        .card(Card(title: say("A full week"), detail: say("Your apps still lock."))),
        .button(PageButton("ok", say("OK"), .outline)),
        .button(PageButton("wait", say("Don’t wait"), .outline)),
        .card(Card(title: say("Your weekly review is ready"), opens: "review")),
        .rows([
          Row("move", say("This week"), end: .toggle(true), mark: .handle),
          Row(
            "off", say("Study lock"), detail: say("Weekdays"), end: .toggle(false), mark: .handle),
          Row("tick", say("Pay the phone bill"), end: .tick(true)),
          Row("apps", say("Night"), end: .apps(shown: 4, more: say("+2"))),
          Row("set", say("Alarms"), end: .button(say("Allow"))),
          Row("lock", time: say("11:10 pm"), say("6 apps lock"), locked: true),
        ]),
      ],
      main: PageButton("delete", say("Delete all of it"), .delete))
  }

  /// Letters that hang below the line or reach above it, in the styles with the tightest lines.
  static func letters(_ id: PageID) -> Page {
    Page(
      id, .list, title: say("Ågypsy quay, Åpply"),
      parts: [
        .bigTime(
          above: say("Ågypsy quay"), value: say("Åg 11:10 pm"), below: say("Åpply by July"),
          locked: false, opens: nil),
        .card(Card(label: say("Åpply"), title: say("gypsy Å to py"), locked: true)),
        .heading(say("Ågypsy quay")),
        .words(say("Ågypsy quay, sleeping and typing by July.")),
      ])
  }
}
