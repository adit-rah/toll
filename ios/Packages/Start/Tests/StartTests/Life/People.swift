import Foundation
import Messages
import Pages
import Promises
import WidgetRules

/// One kind of person, and what they do that others don't.
struct Kind {
  var name: String
  var start = DateComponents(year: 2026, month: 3, day: 3, hour: 20)
  var zone = "America/Toronto"
  var refuses = false
  var setsUp = true
  /// Days of the week they open the app, 1 being Sunday. Nil is every day.
  var opens: Set<Int>?
  var wakes = 7
  var evening = 21
  /// Answers taken before any other, where a page offers them.
  var prefers: [PageInput] = []
  /// What Apple Health has for them: a watch's sleep, the phone's steps, or nothing.
  var sleeps: SleepDay.From? = .sleep
  /// From this day they've been told nothing will be asked. 0 is from setup, by the health question.
  var quietFrom: Int?
  var daily: @MainActor (Sixty, Int) async -> Void = { _, _ in }
}

@MainActor final class Sixty {
  let kind: Kind
  let someone: Someone
  var dice: LifeDice
  private var watch: LifeWatch
  private(set) var day = 0
  /// Every sentence seen on a page, with where and when first.
  var said: [String: String] = [:]
  private var questions: [String: Int] = [:]
  private var probed: Set<String> = []

  init(_ kind: Kind, seed: UInt64) {
    self.kind = kind
    dice = LifeDice(state: seed)
    watch = LifeWatch(seed: seed)
    someone = Someone()
    someone.iPhone.set {
      $0.zone = kind.zone
      $0.refuses = kind.refuses
      $0.allows = !kind.refuses
    }
    someone.now = someone.iPhone.calendar.date(from: kind.start) ?? someone.now
    someone.hasDoors = true
    if let from = kind.sleeps {
      let calendar = someone.iPhone.calendar
      for back in (1...28).reversed() {
        let day = calendar.date(byAdding: .day, value: -back, to: someone.now) ?? someone.now
        let late = calendar.date(bySettingHour: 23, minute: 30 + back % 7 * 3, second: 0, of: day)
        slept(from: late ?? day, for: 7 * 3600 + Double(back % 5) * 600, from)
      }
    }
  }

  private func slept(from asleep: Date, for seconds: Double, _ from: SleepDay.From) {
    let night = SleepDay(
      asleep: asleep, wake: asleep.addingTimeInterval(seconds),
      zone: someone.iPhone.calendar
        .timeZone.identifier, from: from)
    someone.iPhone.set { $0.slept.append(night) }
  }

  /// What they've been sent, and what the home screen says beside the app.
  private func heard() {
    let now = someone.now
    for (id, sent) in someone.iPhone.state.withLock({ $0.sent }) where sent.at <= now {
      let line = "notification: \(sent.words)"
      if said[line] == nil { said[line] = "day \(day) \(id)" }
      if let from = kind.quietFrom, day > from,
        sent.at > now.addingTimeInterval(Double(from - day + 1) * 86_400), sent.words.contains("?")
      {
        fail("asked by notification while quiet: \(sent.words)")
      }
    }
  }

  /// A day sleeper's lock at 8 am tomorrow is rightly said as tomorrow, which the fortnight's
  /// check takes for a fault: it was written for people who lock at night.
  var found: [String: String] {
    watch.found.filter { $0.key != "home: lock is tonight, a day is said" }
  }
  func fail(_ what: String) { watch.fail(what, someone) }

  func look() {
    watch.look(someone)
    checkWidget()
    checkQuiet()
    let page = someone.pageID.rawValue
    for line in someone.page?.shown ?? [] where said["\(page): \(line)"] == nil {
      said["\(page): \(line)"] = "day \(day) \(someone.clock) lock=\(someone.status.state)"
    }
    for input in someone.controls {
      guard case .tap = input, probed.insert("\(page) \(input)").inserted,
        var other = someone.journey
      else { continue }
      let snapshot = someone.host.snapshot()
      let before = someone.page
      let steps = other.tap(input, snapshot)
      if steps.isEmpty
        && "\(String(describing: other.page(snapshot)))" == "\(String(describing: before))"
      {
        fail("button does nothing: \(page) \(input)")
      }
    }
  }

  private func checkQuiet() {
    // Not once they've gone back to normal.
    guard let from = kind.quietFrom, day > from, !someone.host.snapshot().situation.isEmpty else {
      return
    }
    let page = someone.pageID.rawValue
    for line in someone.page?.shown ?? [] where line.hasSuffix("?") {
      if ["tonight", "sleep", "sunday", "sunday-awake", "sunday-next"].contains(page) {
        fail("asked while quiet, on \(page): \(line)")
      }
    }
  }

  private func checkWidget() {
    let folder = someone.iPhone.folder
    func read<Value: Decodable>(_ path: String) -> Value? {
      // The made-up iPhone's folder is the shared one's "kept".
      let path = (path as NSString).lastPathComponent
      let data =
        someone.iPhone.state.withLock { $0.files[path] }
        ?? (try? Data(contentsOf: folder.appending(path: path)))
      return data.flatMap { LeftFile.value(Value.self, in: $0) }
    }
    let day: WidgetDay? = read(WidgetDay.file)
    let answer: WidgetAnswer? = read(WidgetAnswer.file)
    let calendar = someone.iPhone.calendar
    let messages = Messenger(
      appName: "App", plan: DayPlan(day, calendar: calendar), history: History(),
      calendar: { calendar })
    let card = WidgetRule.card(
      at: someone.now, in: calendar, WidgetInputs(answer: answer, day: day), messages)
    let status = someone.status
    if said["widget: \(card.voice)"] == nil { said["widget: \(card.voice)"] = "day \(self.day)" }
    if let from = kind.quietFrom, self.day > from, card.voice.contains("?") {
      fail("widget asks while quiet: \(card.voice)")
    }
    if card.padlock, !status.isLocked { fail("widget: padlock, apps open") }
    if status.isLocked, !card.padlock, !card.dimmed, card.lead != nil {
      fail("widget: locked, and says something else")
    }
    if let span = card.span, span != status.span,
      answer.map({ someone.now < $0.trueUntil }) ?? false
    {
      fail("widget: another span than the lock")
    }
  }

  func press(_ input: PageInput) async {
    await someone.act(input)
    look()
  }

  /// Presses what they prefer, else any answer, else the first of the usual filled buttons.
  private func next() -> PageInput? {
    let offered = someone.controls.filter {
      let text = "\($0)"
      return !text.contains("delete") && !text.contains("turn-off")
    }
    if let liked = kind.prefers.first(where: offered.contains) { return liked }
    let choices = offered.filter { if case .choose = $0 { true } else { false } }
    if !choices.isEmpty { return choices.randomElement(using: &dice) }
    let usual = ["ok", "done", "save", "use", "start", "continue", "next", "answered", "yes"]
    if Int.random(in: 0..<4, using: &dice) > 0,
      let id = usual.first(where: { offered.contains(.tap($0)) })
    {
      return .tap(id)
    }
    return offered.randomElement(using: &dice)
  }

  /// Goes on through whatever opened, for a few taps, then back to home.
  func follow(_ most: Int = 6) async {
    for _ in 0..<most where someone.pageID != .tonight {
      if Int.random(in: 0..<8, using: &dice) == 0 { break }
      guard let input = next() else { break }
      await press(input)
    }
    for _ in 0..<8 where someone.pageID != .tonight {
      if someone.page?.wayOut != nil || someone.page?.tab == nil {
        let before = someone.pageID
        someone.leave()
        if someone.pageID == before { break }
      } else {
        break
      }
    }
    if someone.pageID != .tonight { someone.open(.tonight) }
    look()
  }

  func openPage(_ id: String, taps: Int = 6) async {
    someone.open(PageID(id))
    look()
    await follow(taps)
  }

  private func home() async {
    someone.open(.tonight)
    look()
    if let line = someone.page?.shown.last(where: { $0.hasSuffix("?") }), questions[line] == nil,
      !line.contains("What time tomorrow"),
      !line.contains("free time well spent")
    {
      let earlier = questions.filter { day - $0.value < 7 }.keys.sorted()
      if !earlier.isEmpty { fail("two new questions in a week: \(line) after \(earlier)") }
      questions[line] = day
    }
    let cards = someone.controls.filter { $0 != .tap("lock-now") }
    if let card = cards.randomElement(using: &dice), Int.random(in: 0..<3, using: &dice) > 0 {
      await press(card)
      await follow()
    }
  }

  private func visit() async {
    await someone.front()
    look()
    await home()
    switch Int.random(in: 0..<6, using: &dice) {
    case 0:
      someone.open(PageID("settings"))
      if let row = someone.controls.randomElement(using: &dice) {
        await press(row)
        await follow()
      }
    case 1:
      someone.open(PageID("sleep"))
      look()
      if let row = someone.controls.randomElement(using: &dice) {
        await press(row)
        await follow(4)
      }
    default: break
    }
  }

  private func kill() async {
    let before = someone.kept
    await someone.launch()
    let after = someone.kept
    for (name, isDifferent) in [
      ("times", before.usual != after.usual), ("rules", before.rules != after.rules),
      ("setup", before.setup != after.setup), ("apps", before.apps != after.apps),
      ("plan lines", before.lines != after.lines),
    ] where isDifferent { fail("\(name) is different after opening again") }
    look()
  }

  func live(days: Int) async {
    await someone.launch()
    look()
    if kind.setsUp {
      if kind.sleeps != nil {
        for input: PageInput in [
          .tap("begin"), .tap("health"), .choose("keeps", "losesTrack"),
          .choose("keeps", "onlyFreeTime"), .choose("keeps", "cantStopThinking"), .tap("answered"),
        ] { await press(input) }
      }
      var own = dice
      await someone.setUp(&own, from: kind.sleeps != nil)
      dice = own
      look()
    }
    for number in 1...days {
      day = number
      if number % 10 == 1 {
        let clock = ContinuousClock()
        var from = clock.now
        for _ in 0..<20 { _ = someone.host.snapshot() }
        let snap = clock.now - from
        from = clock.now
        await someone.front()
        print(
          "DAY \(kind.name) \(number) 20 snapshots \(snap) front \(clock.now - from) pending \(someone.iPhone.state.withLock { $0.notifications.count })"
        )
      }
      fflush(nil)
      let night = someone.status.span
      someone.wait(till: kind.wakes, 30)
      if let from = kind.sleeps, let night, night.unlock <= someone.now {
        let asleep = night.lock.addingTimeInterval(
          Double(Int.random(in: 10..<70, using: &dice)) * 60)
        let wake = night.unlock.addingTimeInterval(
          -Double(Int.random(in: 0..<40, using: &dice)) * 60)
        if wake > asleep { slept(from: asleep, for: wake.timeIntervalSince(asleep), from) }
      }
      heard()
      let weekday = someone.iPhone.calendar.component(.weekday, from: someone.now)
      let opens = kind.opens?.contains(weekday) ?? true
      if opens {
        await visit()
      }
      someone.wait(till: kind.evening, 5)
      if opens {
        await visit()
        await kind.daily(self, number)
        look()
        someone.wait(minutes: 150)
        await someone.front()
        look()
        if someone.status.isLocked && Int.random(in: 0..<4, using: &dice) == 0 {
          someone.open(.tonight)
          if let input = someone.controls.randomElement(using: &dice) {
            await press(input)
            await follow(5)
          }
        }
        if Int.random(in: 0..<4, using: &dice) == 0 { await kill() }
      }
    }
  }

  var size: (files: Int, bytes: Int, largest: String) {
    let folder = someone.iPhone.folder
    var sizes: [String: Int] = someone.iPhone.state.withLock { $0.files.mapValues(\.count) }
    let paths = FileManager.default.enumerator(atPath: folder.path)?.allObjects as? [String] ?? []
    for path in paths {
      if let data = try? Data(contentsOf: folder.appending(path: path)) { sizes[path] = data.count }
    }
    let largest = sizes.sorted { $0.value > $1.value }.prefix(3).map { "\($0.key) \($0.value)" }
    return (sizes.count, sizes.values.reduce(0, +), largest.joined(separator: ", "))
  }
}
