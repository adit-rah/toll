import Foundation
import Promises

/// The rest of the parts.
extension DemoPages {
  static func parts6(_ id: PageID, _ now: Snapshot) -> Page {
    Page(
      id, .list, wayOut: .back, title: say("Pickers and steps"),
      corner: PageButton("help", say("Help")),
      parts: [
        .timePicker(id: "wake", name: say("Wake up"), value: TimeOfDay(7)),
        .listening(say("Listening")),
        .steps([
          say("Touch and hold an empty part of your Home Screen."),
          say("Tap Edit, then Add Widget."),
        ]),
        .bullets([say("No plan, suggestions or questions"), say("No sleep times or alarms")]),
        .button(PageButton("say", say("Say them instead"), .outline, symbol: .microphone)),
        .button(PageButton("source", say("Where this comes from"), .link)),
        .progress(done: 3, of: 7, spoken: say("3 of 7")),
      ],
      main: PageButton("add", say("Add free time"), .main),
      others: [PageButton("end", say("End free time"), .outline)], beside: true,
      finePrint: say("By continuing, you confirm you’re 18 or older."))
  }

  static func parts7(_ id: PageID) -> Page {
    let look = WindowLook(window: .rooftops, shape: .panes, frame: .white)
    let names: [(WindowLook.Frame, String)] = [
      (.night, "Night"), (.white, "White"), (.wood, "Wood"), (.blue, "Blue"), (.red, "Red"),
      (.green, "Green"),
    ]
    return Page(
      id, .list, wayOut: .back, title: say("Frames and links"),
      parts: [
        .linkPreview(
          FriendWindow(look: look, hour: .evening, lightIsOn: true),
          title: say("A window for you"), detail: say("Hang yours next to it")),
        .windows(
          id: "strip",
          [
            WindowChoice(.rooftops, say("Rooftops")), WindowChoice(.openSea, say("Open sea")),
            WindowChoice(.plainSky, say("Plain sky")),
          ], chosen: .rooftops, showing: .strip),
        .shapes(
          id: "shape",
          [
            Choice("plain", say("Plain")), Choice("panes", say("Four panes")),
            Choice("arch", say("Arch")), Choice("round", say("Round")),
          ], chosen: .panes),
        .frameColors(
          id: "color", names.map { FrameColor($0.0, say($0.1)) }, chosen: .white),
        .group(
          say("While you slept"),
          [
            Row("sam", say("Sam"), end: .nothing(say("Goodnight"))),
            Row("noor", say("Noor"), end: .nothing(say("Talk tomorrow"))),
          ]),
        .warning(
          say("If you feel sleepy, don’t drive."),
          detail: say("Coffee and naps don’t replace sleep."),
          action: PageButton("maps", say("Show me transit in Maps"))),
        .card(Card(title: say("Night"), detail: say("11:10 pm to 7:00 am"), opens: "n", apps: 4)),
      ])
  }

  static func parts8(_ id: PageID) -> Page {
    let week =
      [(20, nil), (110, "1 h 50 min"), (30, nil), (15, nil), (45, nil)]
      as [(Int, String?)]
    let days = ["M", "T", "W", "T", "F"]
    let nights = [670, 700, 685, 660, 720, 730, 725, 760]
    return Page(
      id, .list, wayOut: .close, title: say("More charts"),
      parts: [
        .chart(
          Chart(
            .bars,
            marks: week.enumerated().map {
              Chart.Mark(say(days[$0]), from: $1.0, value: $1.1.map(say))
            }, lines: [], spoken: say("Tuesday had the most free time."))),
        .chart(
          Chart(
            .dots,
            marks: nights.enumerated().map { Chart.Mark(nil, from: $1, second: $0 > 3) },
            lines: [.init(at: 660, say("11 pm")), .init(at: 720, say("midnight"))],
            spoken: say("Two groups of nights."),
            series: [
              .init(say("No coffee"), average: 678, value: say("11:18 pm")),
              .init(say("Dim lights"), average: 734, value: say("12:14 am")),
            ])),
        .chart(
          Chart(
            .dots,
            marks: nights.enumerated().map { Chart.Mark(nil, from: $1, second: $0 > 5) },
            lines: [.init(at: 660, say("11 pm"))], spoken: say("Weekdays and weekends."),
            series: [.init(say("Weekdays")), .init(say("Weekends"))])),
      ])
  }

  static func goodnight(_ id: PageID) -> Page {
    Page(
      id, .whole, wayOut: .anywhere(say("Tap anywhere to close")), title: say("Goodnight."),
      lead: say("Apps locked until 7:00 am."))
  }
}
