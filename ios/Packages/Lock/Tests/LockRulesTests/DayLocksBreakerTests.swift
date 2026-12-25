import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// The hour of help, what the widget reads, and what can be taken back about a daytime lock.
struct DayLocksBreakerTests {
  private let study = UUID()
  private let own = AppChoice(data: Data([9]), count: 2)

  private func locked(_ hour: Int = 1) throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(hour < 12 ? 8 : 7, hour))
    return (lived, try #require(lived.phone as? MadeUpIPhone))
  }

  private func daytime(_ from: Int, _ to: Int) -> DaytimeLock {
    DaytimeLock(id: study, name: "", weekdays: Set(1...7), from: .init(from), to: .init(to))
  }

  // MARK: The widget's file

  /// The app couldn't ask the lock, so nobody has looked since.
  @Test(arguments: [false, true]) func theWidgetAfterTheLastWayOut(refuses: Bool) throws {
    let (lived, phone) = try locked()
    phone.refuses = { _ in refuses }
    _ = BareWayOut(phone, wait: { _ in }, forget: phone.removeAnswer).open(
      at: lived.now, in: lived.calendar)
    lived.now += 60
    #expect(!lived.isShut && lived.wrongAnswer(phone.answer) == nil)
  }

  /// A way out just before everything is deleted. Its timer still calls.
  @Test(arguments: [false, true]) func deletedAfterTheLastWayOut(stays: Bool) throws {
    let (lived, phone) = try locked()
    let end = try #require(
      BareWayOut(phone, wait: { _ in }).open(at: lived.now, in: lived.calendar).locksAgain)
    let timers = phone.timers
    lived.now += 20
    lived.send(.deleteEverything)
    if stays { phone.timers = timers }
    lived.use(to: end + 600)
    #expect(phone.answer == nil && phone.files.isEmpty && !lived.isShut)
  }

  // MARK: The hour of help

  /// The clock is set back during the hour, and the phone restarted, so its own seconds say nothing.
  /// Then no end can be proven, the lock's own either. Apps stay open until the next lock, as they do
  /// when nobody asked for anything.
  @Test(arguments: [LockCommand.keepLocked, .unlock(.urgent), .unlockForHelp], [1800.0, 5400])
  func theClockIsSetBack(command: LockCommand, by: Double) throws {
    let (lived, phone) = try locked(5)
    phone.ticks = Ticks(boot: "1", seconds: 0)
    lived.ask(nil)
    lived.send(command)
    lived.now += 60 - by
    phone.ticks = Ticks(boot: "2", seconds: 1)
    lived.ask(nil)
    #expect(!lived.isShut && lived.book.troubles.last?.kind == .clockMoved)
    lived.use(to: try lived.date(8, 7, 30))
    #expect(!lived.isShut && lived.book.unlock == nil)
    lived.use(to: try lived.date(8, 23, 11))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// The clock is set on by more than an hour while they're open. The other phone never asked.
  @Test func theClockGoesPastTheHour() throws {
    let (start, _) = try locked()
    start.phone.ticks = Ticks(boot: "1", seconds: 0)
    start.ask(nil)
    let phones = [Lived(copying: start), Lived(copying: start)]
    for (lived, asks) in zip(phones, [true, false]) {
      lived.ids = Dice(seed: 1)
      lived.send(asks ? .unlockForHelp : .keepLocked)
      for minute in 1...100 {
        lived.now += minute == 20 ? 5400 : 60
        lived.phone.ticks?.seconds += 60
        lived.hear()
        lived.ask(nil)
      }
    }
    let since = phones.map { one in one.book.timers.running.map { "\($0.timer.name) \($0.since)" } }
    #expect(since[0].sorted() == since[1].sorted())
  }

  /// "Only at home" is on, and they're out. They get help on the way home.
  @Test(arguments: [30, -30]) func helpOnTheWayHome(minutes: Int) throws {
    let (lived, _) = try locked(14)
    let home = SavedPlace(
      id: UUID(), name: "", latitude: 1, longitude: 1, meters: 100, isHome: true)
    lived.send(.savePlace(home))
    lived.send(.setRules(NightRules(onlyAtHome: true)))
    lived.use(to: try lived.date(7, 22, 30))
    lived.phone.places = [home.id: false]
    lived.ask(nil, .place)
    lived.use(to: try lived.date(7, 23, 10) + Double(minutes) * 60)
    #expect(lived.send(.unlockForHelp)?.refusal == nil)
    let end = lived.now + 3600
    lived.use(to: lived.now + 600)
    lived.phone.places = [home.id: true]
    lived.ask(nil, .place)
    #expect(!lived.isShut)
    lived.use(to: end - 60)
    #expect(!lived.isShut)
  }

  /// The way out a moment before, which nothing has looked at yet, or in the middle of the hour.
  @Test(arguments: [-20.0, 600, 3480]) func theLastWayOutToo(after: Double) throws {
    let (start, _) = try locked()
    let phones = [Lived(copying: start), Lived(copying: start)]
    for (lived, asks) in zip(phones, [true, false]) {
      let phone = try #require(lived.phone as? MadeUpIPhone)
      lived.ids = Dice(seed: 1)
      func help() { lived.send(asks ? .unlockForHelp : .keepLocked) }
      if after > 0 { help() }
      lived.now += abs(after)
      let end = BareWayOut(phone, wait: { _ in }).open(at: lived.now, in: lived.calendar).locksAgain
      if after < 0 {
        lived.now += 20
        help()
      }
      let open = asks && after != 3480 ? lived.now - max(after, 0) + 3600 : try #require(end)
      lived.use(to: open - 60)
      lived.ask(nil)
      #expect(!lived.isShut, "\(asks)")
      lived.use(to: try lived.date(8, 5))
      lived.ask(nil)
      #expect(lived.isShut && lived.broken() == nil, "\(asks)")
    }
    let notes = phones.map(\.book.note)
    if after != 600 { #expect(notes[0] == notes[1]) }
    #expect(phones[0].book.unlock == nil && phones[0].book.wayOuts == phones[1].book.wayOuts)
  }

  /// A lock of 20 minutes begins and ends inside the hour.
  @Test func aShortLockInsideTheHour() throws {
    let (lived, _) = try locked(14)
    let short = DaytimeLock(
      id: study, name: "", weekdays: Set(1...7), from: .init(15, 10), to: .init(15, 30))
    lived.send(.saveDaytime(short))
    lived.use(to: try lived.date(7, 15))
    lived.send(.unlockForHelp)
    for minute in 1...35 {
      lived.use(to: try lived.date(7, 15, minute))
      #expect(!lived.isShut, "\(minute)")
    }
  }

  /// Two phones live the same life around it, and one asked for help. Two hours later they hold the
  /// same files.
  @Test(arguments: 0..<80) func helpLeavesNothing(seed: Int) throws {
    var dice = Dice(seed: UInt64(seed) &+ 4000)
    let (start, _) = try locked(20)
    let (from, to) = (Int.random(in: 0..<24, using: &dice), Int.random(in: 1..<9, using: &dice))
    start.send(
      .saveDaytime(
        DaytimeLock(
          id: study, name: "", weekdays: [2, 3, 4], from: .init(from), to: .init((from + to) % 24)))
    )
    if Bool.random(using: &dice) { start.send(.choose(own, for: study)) }
    start.phone.ticks = Ticks(boot: "1", seconds: 0)
    start.use(to: start.now + Double(Int.random(in: 0..<40 * 60, using: &dice)) * 60)
    var story = ["\(from)-\((from + to) % 24)", "\(start.now)"]
    let before: [LockCommand] = [
      .skipTonight, .lockNow(from: .app), .unlock(.fiveMinutes), .skipDaytimeToday(study), .imUp,
      .setRules(NightRules(unlocksAWeek: 3)), .deleteDaytime(study), .pause(.ill, until: nil),
    ]
    for _ in 0..<Int.random(in: 0..<3, using: &dice) {
      let command = try #require(before.randomElement(using: &dice))
      start.send(command)
      start.use(to: start.now + Double(Int.random(in: 1..<8, using: &dice)) * 60)
      story.append("\(command)")
    }
    // Nothing that opened them before is still going on.
    start.use(to: start.now + 420)
    start.ask(nil)
    let phones = [Lived(copying: start), Lived(copying: start)]
    let after: [LockCommand] = [
      .skipTonight, .imUp, .unskipDaytime(study), .deleteDaytime(study), .resume,
      .setUsual(UsualHours(every: .init(lock: .init(22, 40), unlock: .init(6)))),
      .setRules(NightRules()), .pause(.chosen, until: nil),
    ]
    let command = try #require(after.randomElement(using: &dice))
    let (at, trouble) = (
      Int.random(in: 1..<55, using: &dice), Int.random(in: 0..<7, using: &dice)
    )
    let by = Double(Int.random(in: -40..<200, using: &dice)) * 60
    story.append("help at \(start.now), \(command) at \(at), trouble \(trouble) by \(by)")
    for (lived, asks) in zip(phones, [true, false]) {
      lived.ids = Dice(seed: 1)
      lived.send(asks ? .unlockForHelp : .keepLocked)
      for minute in 1...150 {
        lived.now += 60
        lived.phone.ticks?.seconds += 60
        if minute == at, trouble < 4 { lived.send(command) }
        if minute == 20 {
          switch trouble {
          case 3: lived.now += by
          case 4: lived.calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
          case 5: lived.phone.timers = [:]
          case 6: lived.phone.ticks = Ticks(boot: "2", seconds: 1)
          default: break
          }
        }
        lived.hear()
        lived.ask(nil)
      }
    }
    // When a timer called can be a minute apart after the clock was set, and says nothing.
    let (asked, not) = (unheard(phones[0].book), unheard(phones[1].book))
    let other = zip(Mirror(reflecting: asked).children, Mirror(reflecting: not).children)
      .filter { "\(sorted($0.value))" != "\(sorted($1.value))" }.compactMap(\.0.label)
    let isSame = asked == not
    #expect(isSame, "\(other) differ in \(story)")
    #expect(phones[0].isShut == phones[1].isShut, "\(story)")
    #expect(phones[0].status == phones[1].status, "\(story)")
  }

  private func unheard(_ book: LockBook) -> LockBook {
    var book = book
    for index in book.timers.running.indices { book.timers.running[index].heard = nil }
    return book
  }

  /// Each hours' weekdays print in any order.
  private func sorted(_ value: Any) -> [Character] { "\(value)".sorted() }

  // MARK: Daytime locks

  /// New apps chosen while it was on, and then it was deleted. Both wait for its end.
  @Test func theNewAppsOfADeletedLockGoToo() throws {
    let (lived, _) = try locked(14)
    lived.send(.saveDaytime(daytime(15, 17)))
    lived.send(.choose(own, for: study))
    lived.use(to: try lived.date(7, 16))
    lived.send(.choose(AppChoice(data: Data([8]), count: 4), for: study))
    lived.send(.deleteDaytime(study))
    lived.use(to: try lived.date(8, 13))
    #expect(lived.book.daytime.isEmpty && lived.book.deletedApps == nil)
    #expect(lived.book.ownApps(of: study) == nil)
  }

  /// The delete button is heard twice.
  @Test func deletedTwiceItComesBackWithItsApps() throws {
    let (lived, _) = try locked(14)
    lived.send(.saveDaytime(daytime(15, 17)))
    lived.send(.choose(own, for: study))
    lived.send(.deleteDaytime(study))
    lived.send(.deleteDaytime(study))
    lived.send(.saveDaytime(daytime(15, 17)))
    #expect(lived.book.ownApps(of: study) == own)
  }

  /// Access was taken away, so iPhone no longer knows what its apps stood for. Deleting it and taking
  /// that back doesn't change this.
  @Test(arguments: [false, true]) func undoDoesntMakeLostAppsGood(deletedFirst: Bool) throws {
    let (lived, phone) = try locked(14)
    lived.send(.saveDaytime(daytime(15, 17)))
    lived.send(.choose(own, for: study))
    if deletedFirst { lived.send(.deleteDaytime(study)) }
    phone.access = .off
    for _ in 0..<2 { lived.ask(nil) }
    phone.access = .allowed
    lived.send(.choose(AppChoice(data: Data([2]), count: 6)))
    #expect(!lived.book.canLock(study))
    if !deletedFirst { lived.send(.deleteDaytime(study)) }
    lived.send(.saveDaytime(daytime(15, 17)))
    let canLock = lived.book.canLock(study)
    #expect(!canLock)
  }

  /// Skipped at 3, taken back at any minute, with the night's lock on or let go.
  @Test(arguments: [LockCommand.keepLocked, .imUp, .skipTonight, .unlock(.urgent), .unlockForHelp])
  func takingASkipBackLeavesTheNight(before: LockCommand) throws {
    for hour in [14, 22] {
      for minute in stride(from: 0, to: 12 * 60, by: 31) {
        let (lived, _) = try locked(14)
        let lock = daytime(hour == 14 ? 21 : 5, hour == 14 ? 1 : 9)
        lived.send(.saveDaytime(lock))
        lived.use(to: try lived.date(hour == 14 ? 7 : 8, hour == 14 ? 20 : 0, 30))
        lived.send(.skipDaytimeToday(study))
        lived.use(to: lived.now + Double(minute) * 60)
        lived.send(before)
        let other = Lived(copying: lived)
        lived.send(.unskipDaytime(study))
        other.ask(nil)
        #expect(lived.book.night == other.book.night && lived.book.ended == other.book.ended)
        #expect(lived.broken() == nil)
        let isInside = lived.book.begun(lock, at: lived.now, in: lived.calendar)
        let end = lived.book.spans(of: lock, at: lived.now, in: lived.calendar)
          .first { $0.contains(lived.now) }?.unlock
        let left = end.map { $0.timeIntervalSince(lived.now) } ?? 0
        if isInside, left >= 900 { #expect(lived.book.isOn(study), "\(hour) \(minute)") }
        if !isInside { #expect(!lived.book.isOn(study)) }
      }
    }
  }
}
