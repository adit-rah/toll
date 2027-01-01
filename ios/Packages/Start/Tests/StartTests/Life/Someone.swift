import Alarm
import AllPages
import Diary
import Foundation
import HealthPages
import Pages
import Promises
import Proof
import SavedFiles
import SetupPages
import StageRules
import StartKeepers
import Synchronization
import TheDay

@testable import Start

/// iPhone's own questions, answered as this person would.
@MainActor private final class SimAsking: AskingPhone {
  let iPhone: SimPhone
  init(_ iPhone: SimPhone) { self.iPhone = iPhone }
  private func said() async {
    while iPhone.state.withLock({ $0.holdsAnswers }) {
      try? await Task.sleep(for: .milliseconds(5))
    }
  }
  func already(_ question: SystemQuestion) async -> Bool? {
    await said()
    return question == .notifications ? iPhone.state.withLock { $0.notificationsAllowed } : nil
  }
  func ask(_ question: SystemQuestion) async -> Bool? {
    if question == .widgetGallery { await said() }
    // As HealthKit: nothing is read until they've been asked.
    if question == .health { iPhone.set { $0.askedSleep = !$0.refuses } }
    switch question {
    case .screenTime:
      if iPhone.refuses { return false }
      iPhone.set { $0.allows = true }
      return true
    default: return !iPhone.refuses
    }
  }
  func chooseApps(_ question: SystemQuestion) async -> AppChoice? {
    iPhone.refuses ? nil : AppChoice(data: Data([1]), count: 3)
  }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

struct Kept: Equatable, Sendable {
  var usual: UsualHours?
  var rules: NightRules
  var setup: SetupKept?
  var apps: Int
  var lines: [String]
}

/// Someone holding the made-up iPhone: they open the app, read the page and tap.
@MainActor final class Someone {
  let iPhone: SimPhone
  var now: Date { didSet { iPhone.set { $0.clock = now } } }
  private(set) var start: SimStart!
  private(set) var host: AppHost!
  private(set) var journey: Journey!
  private var rest: PretendStart
  /// What was done, to print with a failure.
  private(set) var trail: [String] = []

  static let features = AllPages.list

  /// What tells the app that the lock takes too long. Nil is the one that whoever opens the app goes by.
  var countdown: Countdown?
  /// How long the app waits for the taps to stop.
  var quiet = Duration.zero

  /// Draws the pages of a host that has just been made, as the stage does.
  /// Their calendar, when a test gives them one.
  var calendarPhone: (any DayPhone)?
  var draws: @MainActor (AppHost) -> Void = { host in
    // Nothing waits for a page then, and drawing one more takes time.
    guard host.quiet != .zero else { return }
    host.changed = { [weak host] in
      guard let host, host.isKnown else { return }
      host.changed = {}
      Task { @MainActor in _ = host.snapshotForPage() }
    }
  }

  /// With Apple Health, places and alarms behind the app, as on an iPhone. Off for the older lives.
  var hasDoors = false

  /// Told of each step where the app tells its own.
  var diary: Diary?
  private var noted: PageID?
  /// How many pages have come up, however they came.
  private var turns = 0
  private func notePage() {
    guard journey != nil, noted != pageID else { return }
    noted = pageID
    turns += 1
    diary?.note(.stage(.page(pageID)))
  }

  /// 3 March 2026 at this time in Toronto.
  init(hour: Int = 20, minute: Int = 0, earlier: Phone? = nil, on iPhone: SimPhone = SimPhone()) {
    self.iPhone = iPhone
    var made = earlier ?? Phone()
    if earlier == nil {
      made.isEarlier = false
      made.earlier = .nothing
    }
    rest = PretendStart(made)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    now =
      calendar.date(
        from: DateComponents(year: 2026, month: 3, day: 3, hour: hour, minute: minute)) ?? .now
  }

  private func note(_ line: String) { trail.append("\(clock) \(line)") }
  var clock: String {
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.timeZone = iPhone.calendar.timeZone
    format.dateFormat = "EEE d HH:mm"
    return format.string(from: now)
  }

  /// The app killed, if it was running, and opened again. iPhone tells it first that it's leaving.
  func launch() async {
    if let host { await host.settled() }
    start = SimStart(iPhone, rest: rest)
    let folder = iPhone.folder
    let alarms: (any AlarmPart)? = hasDoors ? Alarms(SimClock(iPhone: iPhone)) : nil
    let found = PartContext(kept: folder, files: start.files, alarms: alarms).found
    var keepers: [any HostedPart] =
      [
        SetupKeeper(kept: folder, files: start.files),
        HealthKeeper(kept: folder, files: start.files),
        LockFeelKeeper(kept: folder, files: start.files),
      ] + found
    if let calendarPhone {
      let context = PartContext(kept: folder, files: start.files)
      keepers = keepers.map { $0 is DayKeeper ? DayKeeper(context, phone: calendarPhone) : $0 }
    }
    if hasDoors {
      keepers.append(
        PlaceKeeper(
          SimPlaces(iPhone: iPhone),
          clock: { [weak self] in MainActor.assumeIsolated { self?.now ?? .distantPast } },
          keepSky: { sky, now in
            let settings = found.lazy.compactMap { $0 as? SettingsPart }.first
            return await settings?.carryOut(.window(.setSky(sky)), at: now) == .done
          }))
    }
    let asking = SimAsking(iPhone)
    host = AppHost(
      Starter(start, countdown: countdown ?? .current), phone: asking, keepers: keepers,
      sky: .toronto,
      clock: { [weak self] in MainActor.assumeIsolated { self?.now ?? .distantPast } },
      calendar: { [weak self] in MainActor.assumeIsolated { self?.iPhone.calendar ?? .current } },
      past: { [weak self] now, calendar in
        MainActor.assumeIsolated { self?.nightsBefore(now, in: calendar) ?? [] }
      }, sleep: hasDoors ? SimSleep(iPhone: iPhone) : nil, quiet: quiet)
    draws(host)
    note("launch")
    diary?.note(.started)
    noted = nil
    await front()
    let first = Setup.unfinished(host.snapshot()).last ?? .tonight
    journey = Journey(Self.features, at: first, host.snapshot())
    notePage()
  }

  /// As the app hands them to its pages: the nights that are over, from the first one known.
  private func nightsBefore(_ now: Date, in calendar: Calendar) -> [PastNight] {
    let records = start.lockPart.nights()
    guard let first = records.map(\.night).min() else { return [] }
    let tonight = Night(containing: now, in: calendar)
    return (-84..<0).map { tonight.adding($0, in: calendar) }.filter { $0 >= first }.map { night in
      PastNight(night, records.first { $0.night == night })
    }
  }

  /// Comes back to the front.
  func front() async {
    diary?.note(.cameToFront)
    await host.refresh()
    await host.fillIn()
    for step in Setup.owed(host.snapshot()) { _ = await host.carryOut(step) }
  }

  /// What the page on screen was drawn from. A tap is read with its offer, as the stage reads it.
  private var drawn: Snapshot?

  /// Straight to a page, as a link would.
  func open(_ id: PageID) {
    drawn = host.snapshot()
    journey = Journey(Self.features, at: id, host.snapshot())
    notePage()
  }
  /// From where they are, as a notification does.
  func go(to id: PageID) {
    drawn = host.snapshot()
    journey.go(id, host.snapshot())
    notePage()
  }
  /// The way out at the top of a page.
  func back() {
    journey.back()
    drawn = host.snapshot()
    notePage()
  }
  /// To another app.
  func goAway() async {
    diary?.note(.left)
    await host.leave()
  }

  var page: Page? {
    drawn = host.snapshot()
    return journey.page(host.snapshot())
  }
  var pageID: PageID { journey.pageID }
  var status: LockStatus { host.snapshot().lock }

  func show(_ tab: Page.Tab) {
    diary?.note(.stage(.tab(tab)))
    drawn = host.snapshot()
    journey.show(tab, host.snapshot())
    notePage()
  }

  /// The buttons and rows on screen, by id.
  var controls: [PageInput] { page?.taps(at: now) ?? [] }

  func tap(_ id: String) async { await act(.tap(id)) }

  /// The last tap answered the health question.
  private(set) var lastHealth = false
  private(set) var lastSent = false
  private(set) var sentFrom: PageID?
  private(set) var lastTapped: PageInput?
  private(set) var tappedAt: Date?

  func act(_ input: PageInput) async {
    lastHealth =
      pageID.rawValue == "health-check" && (input == .tap("none") || input == .tap("skip"))
    lastSent = false
    lastTapped = input
    tappedAt = now
    sentFrom = pageID
    note("\(pageID.rawValue): \(input)")
    diary?.note(.stage(.input(input, on: pageID)))
    var inputs = [input]
    while !inputs.isEmpty {
      let next = inputs.removeFirst()
      let steps = journey.tap(next, host.snapshot(), drawn: drawn)
      for step in steps { note("  -> \(step)") }
      await Walk.carryOut(steps) {
        turns
      } turn: {
        journey.follow($0, host.snapshotForPage())
        notePage()
      } hear: {
        inputs.append($0)
      } by: { now in
        if case .send = now[0] { self.lastSent = true }
        let answers = await self.carryOut(now)
        if let page = self.host.toOpen {
          self.host.toOpen = nil
          self.go(to: page)
        }
        return answers
      }
      // As the stage draws it once the tap is done.
      let after = host.snapshotForPage()
      drawn = after
      _ = journey.page(after)
    }
  }

  private func carryOut(_ steps: [PageStep]) async -> [PageInput] {
    guard case .send = steps[0] else { return await carryOut(steps[0]).map { [$0] } ?? [] }
    let host: AppHost = host
    guard let diary else { return await host.carryOut(together: steps) }
    diary.look(at: host.snapshot())
    return await diary.around(
      together: steps, { host.snapshotForPage() }, carry: { await host.carryOut(together: steps) })
  }

  private func carryOut(_ step: PageStep) async -> PageInput? {
    let host: AppHost = host
    guard let diary else { return await host.carryOut(step) }
    diary.look(at: host.snapshot())
    return await diary.around(step, { host.snapshot() }, carry: { await host.carryOut(step) })
  }

  /// The way out in the corner.
  func leave() {
    note("\(pageID.rawValue): way out")
    diary?.note(.stage(.wayOut))
    if case .back = page?.wayOut { journey.back() } else { journey.close() }
    notePage()
  }

  /// Time passes, and iPhone calls the lock's timers on the way. The app isn't running for them.
  func wait(until later: Date) {
    var calls = 0
    while let call = iPhone.nextCall(after: now), call.at <= later, calls < 2000 {
      pass(to: call.at)
      start.lockPart.wake(.timer(call.name, isStart: call.isStart), at: now)
      calls += 1
    }
    pass(to: later)
  }
  private func pass(to later: Date) {
    iPhone.set { $0.ticks += later.timeIntervalSince(now) }
    now = later
  }
  /// Someone sets the clock: no time passes.
  func setClock(by seconds: TimeInterval) {
    note("clock set by \(Int(seconds / 60)) min")
    now.addTimeInterval(seconds)
  }
  func say(_ line: String) { note(line) }
  func wait(hours: Int = 0, minutes: Int = 0) {
    wait(until: now.addingTimeInterval(Double(hours * 3600 + minutes * 60)))
  }
  func wait(till hour: Int, _ minute: Int = 0) {
    let next = iPhone.calendar.nextDate(
      after: now, matching: DateComponents(hour: hour, minute: minute), matchingPolicy: .nextTime)
    wait(until: next ?? now)
  }

  /// What someone chose, which opening the app again mustn't change.
  var kept: Kept {
    let now = host.snapshot()
    return Kept(
      usual: now.usual, rules: now.rules, setup: now.own[.setup], apps: now.lock.apps,
      lines: now.plan?.lines.map(\.kind.rawValue).sorted() ?? [])
  }

  func describe() -> String {
    let taps = controls.map { "\($0)" }.joined(separator: " ")
    let words = page?.shown.joined(separator: "\n    ") ?? "NO PAGE"
    return
      "[\(clock)] \(pageID.rawValue)  lock=\(status.state) shut=\(iPhone.isShut)\n    \(words)\n  taps: \(taps)"
  }
}

extension Page {
  /// Every sentence on it, from the top.
  var shown: [String] {
    func phrases(_ value: Any) -> [String] {
      if let phrase = value as? Phrase { return [phrase.text] }
      return Mirror(reflecting: value).children.flatMap { phrases($0.value) }
    }
    return phrases(self).map { $0.replacingOccurrences(of: "\u{a0}", with: " ") }
  }
}
