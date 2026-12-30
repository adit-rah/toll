import Foundation
import Pages
import Promises
import StandIns

@testable import SetupPages

/// Goes from "Get started" to the page before "Start" with real taps, and remembers every lock time
/// it's told.
struct Walker {
  /// Every way someone can come to a lock time.
  enum Way: String, CaseIterable, Sendable { case sleep, byHand, eachDay, weekends, shifts, bed }
  let person: Person
  let way: Way

  init(_ person: Person, _ way: Way) { (self.person, self.way) = (person, way) }

  private var ticks: Set<String> {
    var ticks = Set(person.keepsUp.map(\.rawValue))
    if way == .eachDay || way == .shifts { ticks.insert("scheduleChanges") }
    if way == .bed { ticks.insert("cantStopThinking") }
    return ticks
  }
  /// Whether what they say after their times leaves the lock where it was.
  private var leavesTheLock: Bool {
    ticks.isDisjoint(with: ["cantStopThinking", "scheduleChanges", "troubleSleeping"])
  }

  func walk(_ phone: Phone) async -> [Clock.Named] {
    if way == .sleep, person.from != .typed {
      let isSteps = if case .steps = person.from { true } else { false }
      phone.sleeps(
        person.asleep, person.awake, weekendLater: person.weekendLater,
        from: isSteps ? .steps : .sleep)
    } else {
      phone.says[.health] = false
    }
    var named: [Clock.Named] = []
    for _ in 0..<20 where phone.page != .firstPlan {
      await fillIn(phone)
      // A time named before an answer that moves the lock is named again after it.
      if phone.state.kept.answered || leavesTheLock {
        let said = Clock.named(on: phone.drawn)
        // One time for every night, until they say on the same page that weekends differ.
        let isWeek = phone.page == .typeTimes && way == .weekends
        named += said.map { isWeek ? $0.only(1...5) : $0 }
      }
      await goOn(phone)
    }
    return named
      + Clock.nights(phone.drawn).map {
        .init(
          page: .firstPlan, words: "the plan", lock: $1.lock, unlock: $1.unlock, evenings: [$0])
      }
  }

  // MARK: - Their times

  private func fillIn(_ phone: Phone) async {
    let lock = person.asleep.adding(-30)
    switch phone.page {
    case .typeTimes: await set(phone, "", person.asleep, person.awake)
    case .weekendTimes:
      let later = max(90, person.weekendLater)
      await set(phone, "weekend-", person.asleep.adding(later), person.awake.adding(later))
    case .lockTimes:
      await setLock(phone, "", lock.adding(-20), person.awake)
      guard way == .weekends else { return }
      await phone.choose("weekends", "differ")
      await setLock(phone, "weekend-", lock.adding(100), person.awake.adding(60))
    case .lockDays where way == .eachDay || way == .shifts:
      for evening in way == .shifts ? [2, 3, 4] : [1, 3, 6, 7] {
        await phone.tap("evening-\(evening)")
        let later = evening < 6 ? 15 : 40
        if way == .shifts {
          await setLock(phone, "", .init(8, 30), .init(16))
        } else {
          await setLock(phone, "", lock.adding(later), person.awake.adding(later))
        }
        phone.page = .lockDays
      }
    default: break
    }
  }

  private func set(_ phone: Phone, _ prefix: String, _ from: TimeOfDay, _ to: TimeOfDay) async {
    await step(phone, [(prefix + "asleep", from), (prefix + "awake", to)])
  }
  private func setLock(_ phone: Phone, _ prefix: String, _ from: TimeOfDay, _ to: TimeOfDay) async {
    await step(phone, [(prefix + "lock", from), (prefix + "unlock", to)])
  }

  /// An hour at a time on both ends, as the page never lets the night get too long or too short.
  private func step(_ phone: Phone, _ wanted: [(id: String, time: TimeOfDay)]) async {
    for _ in 0..<40 {
      var isThere = true
      for (id, time) in wanted {
        let steps = Self.value(phone.drawn, id).minutes(to: time) / 5
        if steps == 0 { continue }
        isThere = false
        await phone.put(.step(id, min(12, max(-12, steps))))
      }
      if isThere { return }
    }
  }

  private static func value(_ page: Page, _ id: String) -> TimeOfDay {
    for case .steppers(let some) in page.parts {
      if let found = some.first(where: { $0.id == id }) { return Clock.times(found.value.text)[0] }
    }
    return TimeOfDay(0)
  }

  private func goOn(_ phone: Phone) async {
    switch phone.page {
    case .sleepTimes: await phone.tap(way == .sleep ? "health" : "type")
    case .typeTimes where way == .weekends && !phone.state.choosesLock:
      await phone.choose("weekends", "differ")
    case .keepsUp:
      for tick in ticks.sorted() { await phone.choose("keeps", tick) }
      await phone.tap("answered")
    case .howOften: await phone.choose("often", "less")
    case .daySleep: await phone.choose("day", "yes")
    default: if let main = phone.drawn.main { await phone.tap(main.id) }
    }
  }
}
