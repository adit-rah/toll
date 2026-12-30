import Foundation
import Pages
import Promises
import StageRules

@testable import Start

/// A page, and what's tapped on it.
struct TryTap: Sendable, CustomStringConvertible {
  let page: String
  let inputs: [PageInput]
  init(_ page: String, _ inputs: PageInput...) { (self.page, self.inputs) = (page, inputs) }

  var description: String {
    let last = inputs.map { "\($0)" }.last ?? ""
    return "\(page): \(last.replacingOccurrences(of: "Promises.", with: ""))"
  }

  /// Its page says that apps are locked, which only the lock can say.
  var asksTheLockItself: Bool { inputs.last == .tap("lock") }

  /// The commonest ones once setup is over. None asks iPhone a question, locks apps now, buys anything or
  /// deletes everything.
  static let ordinary: [TryTap] = [
    .init("tonight", .tap("lock-now")), .init("tonight", .tap("freeTime")),
    .init("tonight-why", .tap("later-or-skip")),
    .init("lock-later", .choose("later", "10")), .init("lock-later-time", .tap("save")),
    .init("skip-tonight", .tap("skip-now")),
    .init("why-goOutside", .tap("take-out")), .init("why-lastCoffee", .tap("add")),
    .init("change-dimLights", .time("time", TimeOfDay(21, 45)), .tap("save")),
    .init("change-goOutside", .time("time", TimeOfDay(7, 45)), .tap("save")),
    .init("lock-times", .time("lock", TimeOfDay(23, 15)), .tap("save")),
    .init("weekend-times", .time("lock", TimeOfDay(23, 45)), .tap("save")),
    .init("unlocks", .choose("unlocks", "5"), .tap("save")),
    .init("daytime-lock", .toggle("on", true)),
    .init("daytime-hours", .time("from", TimeOfDay(10, 0)), .tap("done")),
    .init("night-lock", .toggle("vibrate", false)),
    .init("pause", .choose("pause", "tonight")), .init("pause", .choose("pause", "week")),
    .init("ill", .tap("until-better")), .init("ill", .tap("keep-locking")),
    .init("away", .choose("back", "day")), .init("something-changed", .choose("changed", "ill")),
    .init("settings", .tap("times")), .init("notifications", .toggle("ask-free-time", false)),
    .init("edit-home", .toggle("tasks", false)), .init("edit-home", .tap("save")),
    .init("ask-coffee", .choose("answer", "morning")),
    .init("ask-leaving", .tap("save")), .init("how-slept", .tap("well")),
    .init("health-check", .tap("none")),
    .init("sleepy-by-day", .choose("sleepy", "rarely")),
    .init("free-time", .step("ends", 1), .tap("save")),
    .init("tasks", .type("words", "Milk"), .tap("make")),
    .init("something-big-day", .tap("next")),
    .init("ramadan", .tap("save")), .init("shift-times", .tap("save")),
    .init("windows", .choose("free", "sea")), .init("setup-window", .tap("hang")),
    .init("not-working", .choose("what", "cant")), .init("sunday-next", .tap("done")),
    .init("voice-names", .choose("topic", "food"), .tap("save")),
    .init("ask-about", .choose("locking", "yes")),
  ]
}

extension Someone {
  /// Setup's own taps, in order, for someone who types their times and chooses apps.
  static let wholeSetup: [PageInput] = [
    .tap("begin"), .tap("type"), .step("asleep", 1), .tap("use"), .choose("keeps", "losesTrack"),
    .choose("keeps", "onlyFreeTime"), .choose("keeps", "cantStopThinking"), .tap("answered"),
    .tap("bed-set"), .tap("choose"), .tap("choose"), .toggle("reminder", false),
    .toggle("reminder", true),
    .tap("start"), .tap("hang"), .tap("home"),
  ]

  func setUpAtOnce() async {
    await launch()
    for input in Self.wholeSetup { await act(input) }
    for id in ["skip", "done", "not-now", "no-thanks"] where pageID != .tonight { await tap(id) }
  }
}
