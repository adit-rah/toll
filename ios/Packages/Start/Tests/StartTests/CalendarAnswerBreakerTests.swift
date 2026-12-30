import Foundation
import Promises
import SavedFiles
import StandIns
import StartKeepers
import Testing
import TheDay

@testable import Start

// Timed: it waits in real seconds for work that ends by itself.

private struct Quiet: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// iPhone is asked about the calendar once at each return, and may take its time over it.
@MainActor @Suite(.serialized) struct CalendarAnswerBreakerTests {
  private let folder = Folder()
  private let now = Date(timeIntervalSince1970: 1_797_872_400)

  /// Goes by what iPhone last said, as the app's own does.
  private final class SlowDay: DayPhone {
    var isAllowed: Bool?
    var takes = Duration.zero
    var asked = 0
    private var said: Bool??
    init(_ isAllowed: Bool?) { self.isAllowed = isAllowed }
    var allowed: Bool? {
      if let said { return said }
      said = .some(isAllowed)
      return isAllowed
    }
    func readAhead() async {
      asked += 1
      let now = isAllowed
      if takes > .zero { try? await Task.sleep(for: takes) }
      said = .some(now)
    }
    func ask() async -> Bool {
      isAllowed = true
      await readAhead()
      return true
    }
    func calendars() -> [NamedCalendar] { allowed == true ? [.init(id: "w", name: "Work")] : [] }
    var events: [DateInterval] = []
    func busy(in id: String, _ day: DateInterval) -> [DateInterval] {
      allowed == true ? events.filter(day.intersects) : []
    }
    func busy(_ span: DateInterval) -> [DateInterval] {
      allowed == true ? events.filter(span.intersects) : []
    }
    var changed: () -> Void = {}
    func ring(at: Date?) async {}
  }

  /// What was last drawn, as the stage does it: whenever the host says that something changed.
  private final class Drawn { var last: Snapshot? }

  private func opened(_ day: SlowDay) async -> (AppHost, Drawn) {
    var phone = Phone()
    phone.planFile = .aPlan
    let host = AppHost(
      Starter(PretendStart(phone)), phone: Quiet(),
      keepers: [DayKeeper(folder.context, phone: day)], sky: .toronto, clock: { now },
      calendar: { .current })
    let drawn = Drawn()
    host.changed = { [weak host] in
      Task { @MainActor in if let host, host.isKnown { drawn.last = host.snapshotForPage() } }
    }
    await read(host, drawn)
    return (host, drawn)
  }
  private func read(_ host: AppHost, _ drawn: Drawn) async {
    await host.refresh()
    drawn.last = host.snapshotForPage()
    await host.fillIn()
    drawn.last = host.snapshotForPage()
  }

  /// At once, after a moment, and after the page has stopped waiting for it.
  @Test(arguments: [true, false], [Duration.zero, .milliseconds(200), .milliseconds(1500)])
  func whatChangedWhileAwayIsOnThePage(_ was: Bool, _ takes: Duration) async {
    let day = SlowDay(was)
    day.takes = takes
    let (host, drawn) = await opened(day)
    #expect(drawn.last?.allowed[.calendar] == was, "The first page")
    day.isAllowed = !was
    await read(host, drawn)
    // Not after so long: a busy computer takes its time.
    for _ in 0..<2000 where drawn.last?.allowed[.calendar] != !was {
      try? await Task.sleep(for: .milliseconds(5))
    }
    #expect(drawn.last?.allowed[.calendar] == !was, "The page still says what iPhone said before")
  }

  /// Answered while the page is open, with an event tomorrow morning. The plan hears of it, and of it being
  /// moved.
  @Test func anEventIsHeardAndSoIsItsChange() async {
    let day = SlowDay(nil)
    day.takes = .milliseconds(300)
    let keeper = DayKeeper(folder.context, phone: day)
    var look = Snapshot.standIn(
      People.losesTrack, at: TimeOfDay(18, 0), night: Night(containing: now, in: .current))
    look.now = now
    let start = look.calendar.startOfDay(for: now).addingTimeInterval(31 * 3600)
    day.events = [DateInterval(start: start, duration: 1800)]
    #expect(keeper.calendarTimes(look) == nil)
    #expect(await keeper.ask(.calendar) == true)
    #expect(keeper.calendarTimes(look)?.firstStart == start)
    var isTold = false
    keeper.planShouldHear = { isTold = true }
    day.events = [DateInterval(start: start.addingTimeInterval(3600), duration: 1800)]
    day.changed()
    #expect(isTold)
    #expect(keeper.calendarTimes(look)?.firstStart == start.addingTimeInterval(3600))
  }
}
