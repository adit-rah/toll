import Foundation
import Pages
import Promises
import SetupPages
import Words

/// The home screen while it's being put together: the big time in the sky, then the land's list, its one
/// extra and its buttons.
struct Screen {
  let now: Snapshot
  let state: Home.State
  let words: TonightWords
  var parts: [Part] = []
  /// Soonest first. How many of them are shown depends on what else is there.
  var list: [Row] = []
  /// How many of them, from the first, can be done right now.
  var doable = 0
  var main: PageButton?
  /// "Lock now", and "Lock later" beside it.
  var blocks: [PageButton] = []
  var pinsMain = false
  /// Something went wrong with the lock and the land says what. Everything else can wait, but safety.
  var ownsUp = false

  var shared: SharedWords { words.shared }

  mutating func headline(
    _ above: Phrase, _ value: Phrase, _ below: Phrase? = nil, locked: Bool = false,
    opens: Bool = false
  ) {
    let opens = opens && !now.lock.isNight
    // Nothing drawn says that a tap opens a page. VoiceOver does, and "Apps lock" leads there too.
    let line = opens ? below.map(words.thenOpensTonight) : below
    parts.append(
      .bigTime(
        above: above, value: value, below: line, locked: locked, opens: opens ? "tonight" : nil))
  }

  func button(_ id: String, _ label: Phrase, _ kind: PageButton.Kind = .main) -> PageButton {
    PageButton(id, label, kind, enabled: !state.justSent(id, now))
  }

  mutating func build() {
    switch now.lock.state {
    case .broken(let fault): broken(fault)
    case .notSetUp(let missing): notSetUp(missing)
    case .overdue(let since): unlockedLate(at: now.now, due: since)
    case .skipped: skipped()
    case .paused where Setup.holdsLock(now): held()
    case .paused(_, let until): paused(until)
    case .away: away()
    case .locked(let locked): self.locked(locked)
    case .waiting(let opens): waiting(opens)
    case .unlocked(_, let again): unlocked(again)
    case .due: due()
    case .open:
      // With no apps or no time there's nothing to say a lock time about.
      if now.lock.outlook == .wontLock(.noApps) {
        notSetUp(.apps)
      } else if now.lock.outlook == .wontLock(.noTimes) {
        notSetUp(.times)
      } else if !lastNight() {
        day()
      }
    }
    land()
  }

  /// The list and the one extra, as many as fit beside what always stands.
  private mutating func land() {
    let (extra, warning) = (extra(), warning)
    let hasButtons = main != nil || !blocks.isEmpty
    let reviewsRoom = Land.rows - 1 - (hasButtons ? 1 : 0)
    let outside =
      extra?.which == .question && warning == nil && saysOutsideOnItsPage(within: reviewsRoom)
      ? nil : outside
    let taken = [warning != nil, outside != nil, hasButtons].count { $0 }
    let room = Land.room(
      things: list.count, held: doable, taken: taken,
      extra: extra.map { ($0.rows, $0.which.need) })
    let shown = room.extra ? extra : nil
    if let warning { parts.insert(warning, at: 1) }
    // Said already, in the card about it.
    if case .question = shown?.which,
      now.facts.value(.homeQuestion, at: now.now)?.isCoffeeCard == true
    {
      list.removeAll { $0.id == PlanLineKind.lastCoffee.rawValue }
    }
    var lines = Array(list.prefix(room.things))
    var under: Part?
    // An extra that's a line is the last of the list, and not a list of its own.
    if let shown {
      if case .rows(let more) = shown.part { lines += more } else { under = shown.part }
    }
    if !lines.isEmpty { parts.append(.rows(lines)) }
    parts += [under, outside].compactMap { $0 }
    if blocks.count == 2 {
      parts.append(.pair(blocks[0], blocks[1]))
    } else {
      parts += blocks.map { .button($0) }
    }
  }

  // MARK: The open day and evening

  private mutating func day() {
    comingUp()
    if now.saysSlept, let slept = now.slept {
      let night = now.facts.value(.lastNight, at: now.now)
      headline(
        words.youSlept, words.slept(slept),
        night.map { words.span(now.clock($0.lock), now.clock($0.unlock)) }, opens: true)
    } else {
      lockTime()
    }
    lockButtons()
  }

  mutating func lockTime(below: Phrase? = nil) {
    guard let span = now.lock.span else {
      headline(words.noTimes, words.nothingLocks, words.chooseWhen)
      main = button("times", words.setTimes)
      return
    }
    let left = words.left(minutes: now.minutes(until: span.lock))
    let line =
      now.locksAnotherDay
      ? words.nextNight(now.day(span.lock), until: now.clock(span.unlock)) : left
    let above =
      now.lock.state == .open && Setup.isJustDone(now) ? words.allSet : shared.appsLockAt
    headline(above, Phrase(now.clock(span.lock)), below ?? line, opens: true)
  }

  mutating func comingUp() {
    let coming = now.coming()
    list = coming.map(row)
    doable = coming.prefix { $0.canBeDone(at: now.now) }.count
  }

  private func row(_ thing: Coming) -> Row {
    let isOn = thing.isOn(at: now.now)
    let time = isOn ? words.now : Phrase(now.clock(thing.at))
    switch thing.what {
    case .tasks(let left): return Row("tasks", time: words.today, words.tasks(left))
    case .daytime(let id, let name):
      return Row(
        "daytime-\(id.uuidString)", time: time, name.isEmpty ? words.appsLock : Phrase(name))
    case .line(let kind):
      let time = kind == .goOutside && !thing.hasTime ? nil : time
      return Row(kind.rawValue, time: time, name(of: kind, thing, isOn: isOn))
    }
  }

  private func name(of kind: PlanLineKind, _ thing: Coming, isOn: Bool) -> Phrase {
    switch kind {
    case .freeTime:
      isOn
        ? thing.ends.map { words.freeTimeUntil(now.clock($0)) } ?? shared.freeTime : shared.freeTime
    case .dimLights: shared.dimTheLights
    case .tomorrowsTasks: shared.writeTomorrowsTasks
    case .reminder: shared.reminder
    case .lastCoffee: shared.lastCoffee
    case .goOutside:
      now.opensCurtains
        ? words.openTheCurtains : thing.hasTime ? shared.goOutside : words.goOutsideOnceLight
    case .lock: words.appsLock
    case .unlock: words.appsUnlock
    case .alarm: words.alarmStillRings
    }
  }
}
