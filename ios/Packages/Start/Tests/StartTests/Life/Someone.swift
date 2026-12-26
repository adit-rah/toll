import AllPages
import Foundation
import HealthPages
import Promises
import Proof
import SetupPages
import StageRules
import StartKeepers
import Synchronization

@testable import Start

/// iPhone's own questions, answered as this person would.
@MainActor private final class SimAsking: AskingPhone {
  let iPhone: SimPhone
  var send: (LockCommand) async -> Void = { _ in }
  init(_ iPhone: SimPhone) { self.iPhone = iPhone }
  func ask(_ question: SystemQuestion) async -> Bool? {
    switch question {
    case .screenTime:
      iPhone.set { $0.allows = true }
      return true
    case .chooseApps, .chooseAlwaysOpen:
      await send(.choose(AppChoice(data: Data([1]), count: 3)))
      return true
    default: return true
    }
  }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

struct Kept: Equatable {
  var usual: UsualHours?
  var rules: NightRules
  var setup: SetupKept?
  var apps: Int
  var lines: [String]
}

/// Someone holding the made-up iPhone: they open the app, read the page and tap.
@MainActor final class Someone {
  let iPhone: SimPhone
  var now: Date
  private(set) var start: SimStart!
  private(set) var host: AppHost!
  private(set) var journey: Journey!
  private var rest: PretendStart
  /// What was done, to print with a failure.
  private(set) var trail: [String] = []

  static let features = AllPages.list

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

  /// The app killed, if it was running, and opened again.
  func launch() async {
    start = SimStart(iPhone, rest: rest)
    let folder = iPhone.folder
    let choices = NightChoices(kept: folder, disk: iPhone)
    let help = HelpKeeper(choices)
    let found = PartContext(kept: folder, disk: iPhone).found
    let keepers: [any HostedPart] =
      [
        help, SetupKeeper(kept: folder, disk: iPhone), HealthKeeper(kept: folder, disk: iPhone),
        LockFeelKeeper(),
      ] + found
    let asking = SimAsking(iPhone)
    host = AppHost(
      Starter(start), phone: asking, keepers: keepers, sky: .toronto,
      clock: { [unowned self] in MainActor.assumeIsolated { now } },
      calendar: { [unowned self] in MainActor.assumeIsolated { iPhone.calendar } },
      past: { [unowned self] now, calendar in
        MainActor.assumeIsolated { nightsBefore(now, in: calendar) }
      })
    asking.send = { [weak host] in _ = await host?.carryOut(.send(.lock($0))) }
    note("launch")
    await front()
    let first = Setup.unfinished(host.snapshot()).last ?? .tonight
    journey = Journey(Self.features, at: first, host.snapshot())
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
    await host.refresh()
    await host.fillIn()
    for step in Setup.owed(host.snapshot()) { _ = await host.carryOut(step) }
  }

  /// Straight to a page, as a link would.
  func open(_ id: PageID) {
    journey = Journey(Self.features, at: id, host.snapshot())
  }

  var page: Page? { journey.page(host.snapshot()) }
  var pageID: PageID { journey.pageID }
  var status: LockStatus { host.snapshot().lock }

  func show(_ tab: Page.Tab) { journey.show(tab, host.snapshot()) }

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
    var inputs = [input]
    while !inputs.isEmpty {
      let next = inputs.removeFirst()
      for step in journey.tap(next, host.snapshot()) {
        note("  -> \(step)")
        if case .send = step { lastSent = true }
        switch step {
        case .go(let page): journey.go(page, host.snapshot())
        case .back: journey.back()
        case .close: journey.close()
        default: if let answer = await host.carryOut(step) { inputs.append(answer) }
        }
        if let page = host.toOpen {
          host.toOpen = nil
          journey.go(page, host.snapshot())
        }
      }
    }
  }

  /// The way out in the corner.
  func leave() {
    note("\(pageID.rawValue): way out")
    journey.back()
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
