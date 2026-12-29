import Foundation
import FriendsPages
import Keeping
import Messages
import Promises
import StandIns
import StartKeepers
import Testing
import WidgetRules
import Words

@testable import SavedFiles
@testable import Start

private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
  calendar.date(
    from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute))
    ?? .distantPast
}

private struct Deaf: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// The app's host over the lock's own rules, with its files in a folder a widget could read.
@MainActor private final class Home {
  let shared = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  let lock: MadeLock
  let host: AppHost
  let keeper: WidgetDayKeeper
  var now = date(12, 9)
  var redraws = 0

  init() {
    let lock = MadeLock(calendar, in: shared)
    self.lock = lock
    var phone = Phone()
    phone.isEarlier = false
    phone.earlier = .nothing
    phone.planFile = .aPlan
    let kept = shared.appending(path: "kept")
    try? FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
    final class Box {
      var home: Home?
    }
    let box = Box()
    keeper = WidgetDayKeeper(PartContext(kept: kept, redraw: { box.home?.redraws += 1 }))
    host = AppHost(
      Starter(PretendStart(phone, real: lock)), phone: Deaf(), keepers: [keeper], sky: .toronto,
      clock: { box.home?.now ?? date(12, 9) }, calendar: { calendar })
    box.home = self
  }

  private func read<Value: Decodable>(_ path: String) -> Value? {
    guard let data = try? Data(contentsOf: shared.appending(path: path)) else { return nil }
    return LeftFile.value(Value.self, in: data)
  }

  var day: WidgetDay? { read(WidgetDay.file) }
  var answer: WidgetAnswer? { read(WidgetAnswer.file) }

  func open() async {
    await host.wake()
    await host.settled()
  }

  func send(_ command: LockCommand) async {
    _ = await host.carryOut(.send(.lock(command)))
    _ = host.snapshot()
    await host.settled()
  }

  func setUp() async {
    await open()
    await send(.setUsual(UsualHours(every: .init(lock: TimeOfDay(23), unlock: TimeOfDay(7)))))
  }

  func widget() -> WidgetCard {
    let day = day
    let messages = Messenger(
      appName: AppName.current.text, plan: DayPlan(day, calendar: calendar), history: History(),
      calendar: { calendar })
    return WidgetRule.card(
      at: now, in: calendar, WidgetInputs(answer: answer, day: day), messages)
  }

  /// Every minute by a change the lock knows of, and every quarter hour between, which all say the
  /// same.
  private func next(after now: Date, _ span: Span?) -> Date {
    let edges = [answer?.trueUntil, span?.lock, span?.unlock].compactMap { $0 }
    if edges.contains(where: { abs($0.timeIntervalSince(now)) <= 120 }) {
      return now.addingTimeInterval(60)
    }
    let ahead = edges.map { $0.addingTimeInterval(-120) }.filter { $0 > now }
    return min(now.addingTimeInterval(15 * 60), ahead.min() ?? .distantFuture)
  }

  /// A week. iPhone wakes the lock's own extension, never the app, when an answer runs out.
  func liveAWeek(_ note: Comment) async {
    var wrong: [String] = []
    var padlocks = 0
    let end = now.addingTimeInterval(7 * 24 * 3600)
    while now < end {
      if answer.map({ now >= $0.trueUntil }) ?? true { await lock.look(at: now) }
      let status = lock.status(at: now)
      let card = widget()
      padlocks += card.padlock ? 1 : 0
      if card.padlock, !status.isLocked { wrong.append("\(now): a padlock, and it's open") }
      // Locked, it shows the padlock, or is the dark one for someone awake.
      if status.isLocked, !card.padlock, !card.dimmed, card.lead != nil {
        wrong.append("\(now): locked, and it says \(card.voice)")
      }
      if status.isLocked, card.buttons.contains(where: { $0.tap != .undo }) {
        wrong.append("\(now): locked, with a button")
      }
      if let said = card.span, said != status.span {
        wrong.append("\(now): says \(said.lock), is \(String(describing: status.span?.lock))")
      }
      now = next(after: now, status.span)
      // So that the other tests get their turn.
      await Task.yield()
    }
    #expect(padlocks > 0, note)
    #expect(wrong.count == 0, "\(note): \(wrong.prefix(5))")
  }
}

@MainActor @Suite struct WidgetDayKeeperTests {
  @Test func theWidgetAgreesWithTheLockForAWeekWithTheAppNeverOpenedAgain() async throws {
    let home = Home()
    await home.setUp()
    let day = try #require(home.day)
    #expect(day.usual?.byWeekday[2]?.lock == TimeOfDay(23))
    #expect(home.lock.status(at: home.now).span != nil && !home.widget().voice.isEmpty)
    await home.liveAWeek("left alone")
  }

  @Test func itAgreesAfterASkipALockByDayAndNewTimes() async {
    for command in [
      LockCommand.skipTonight, .lockNow(from: .app),
      .setUsual(UsualHours(every: .init(lock: TimeOfDay(21, 30), unlock: TimeOfDay(6)))),
    ] {
      let home = Home()
      await home.setUp()
      home.now = date(12, 20)
      await home.send(command)
      await home.liveAWeek("after \(command)")
    }
  }

  @Test func itIsWrittenAtEveryOpeningAndRedrawnOnlyWhenItReadsDifferently() async throws {
    let home = Home()
    await home.setUp()
    let first = try #require(home.day)
    let redraws = home.redraws
    #expect(redraws > 0)
    home.now.addTimeInterval(600)
    await home.open()
    let second = try #require(home.day)
    #expect(second.from == home.now && second.shows(sameAs: first))
    #expect(home.redraws == redraws)

    await home.send(
      .setUsual(UsualHours(every: .init(lock: TimeOfDay(22), unlock: TimeOfDay(7)))))
    #expect(home.day?.usual?.byWeekday[2]?.lock == TimeOfDay(22))
    #expect(home.redraws > redraws)
  }

  @Test func aButtonOutsideTheAppWritesItAndDeletingTakesItAway() async {
    let home = Home()
    await home.setUp()
    let redraws = home.redraws
    home.now = date(12, 21)
    _ = await home.host.carryOut(fromOutside: .lock(.lockNow(from: .widget)))
    #expect(home.day?.from == home.now)
    #expect(home.redraws > redraws)
    // Deleting everything has every part forget, before the files go.
    await home.keeper.forget()
    #expect(home.day == nil)
  }
}

/// Today's test and tonight's written tasks reach the widget as the day has them.
@MainActor @Test func theTestOfTheDayIsLeftForTheWidget() async throws {
  let home = Home()
  await home.setUp()
  let now = home.now
  var snapshot = Snapshot(
    now: now, calendar: calendar, lock: home.lock.status(at: now), sky: .toronto)
  snapshot.facts[FactKey<String>("test.habit")] = Fact("lateCoffee", source: .told, asOf: now)
  snapshot.tasks = [TomorrowsTask(id: UUID(), text: "A", night: snapshot.night)]
  home.keeper.look(home.host.started, snapshot)
  await home.keeper.settled()
  #expect(home.day?.test?.habit == "lateCoffee")
  #expect(home.day?.test?.on == calendar.startOfDay(for: now))
  #expect(home.day?.tasksWritten == snapshot.night)
}

/// The button under a friend's "Go to bed" is offered only while the friends' own pages would.
@Test func aFriendMayLockOnlyWithinSixHoursAndOnlyOnceHealthAllows() throws {
  let now = date(12, 12)
  let span = Span(lock: date(12, 23), unlock: date(13, 7))
  var snapshot = Snapshot(
    now: now, calendar: calendar,
    lock: LockStatus(.open, span: span, apps: 3, unlocksLeft: nil, version: 0), sky: .toronto)
  #expect(FriendPages.friendMayLock(snapshot) == nil)
  snapshot.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now)
  let window = try #require(FriendPages.friendMayLock(snapshot))
  #expect(window.start == date(12, 17) && window.end < span.lock)
  snapshot.facts[.healthAnswer] = Fact(.careful, source: .told, asOf: now)
  #expect(FriendPages.friendMayLock(snapshot) == nil)
}

/// "Delete everything" shuts the one door, and nothing that was on its way gets through.
@MainActor @Test func onceTheDoorIsShutNoDayIsWritten() async throws {
  let kept = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
  let waiting = Waiting(clock: { date(12, 9) })
  let files = KeptFiles { waiting }
  let day = try #require(
    files.open(.widgetDay, in: kept, format: Format<WidgetDay>()))
  waiting.shut()
  let plan = WidgetDay(
    PretendPlan(file: .aPlan) { _ in }, at: date(12, 9), calendar: calendar, usual: nil,
    window: .rooftops, sky: .toronto)
  #expect(day.write(plan) != .saved)
  #expect(try FileManager.default.contentsOfDirectory(atPath: kept.path).isEmpty)
}
