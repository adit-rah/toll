import Alarm
import Foundation
import Promises
import SafetyCheck
import StandIns
import Testing

@testable import Messages

/// The checks every recipe must pass, run on whatever is in `Recipe.all`. A recipe that never
/// fires in any of these worlds fails too, so a new one can't slip through untried.
struct EveryRecipeTests {
  struct Seen {
    let recipe: Recipe
    let message: Message
    let context: Context
  }

  static let seen: [Seen] = gather()

  private static func worlds(_ night: Night, _ time: TimeOfDay) -> [Context] {
    let words = Words(appName: name)
    var history = History()
    history.askYes = Date(timeIntervalSince1970: 1_790_000_000)
    let base = rich(time, night)
    func context(_ snapshot: Snapshot, _ event: FriendEvent? = nil) -> Context {
      Context(snapshot, history, words, health: .clear, event: event)
    }
    let lockAt = base.lock.span?.lock ?? base.now
    let states: [LockState] = [
      .broken(.accessOff), .broken(.appsGone), .skipped,
      .paused(.chosen, until: base.now.addingTimeInterval(3 * 86_400)), .away,
      .locked(.init(since: base.now, early: true, undoUntil: base.now.addingTimeInterval(10))),
      .unlocked(.fiveMinutes, locksAgain: base.now.addingTimeInterval(300)),
      .overdue(since: base.now.addingTimeInterval(-600)),
    ]
    let offers: [PlanChange] = [
      .earlyStart(Span(lock: lockAt, unlock: lockAt.addingTimeInterval(8 * 3600))),
      .lateEvent(lock: lockAt), .clocksChange(lock: lockAt), .earlier(lock: .init(22, 55)),
      .lockLater(.init(23, 30)), .lockSooner(.init(22, 30)),
      .weekends(lock: .init(0, 10), unlock: .init(8)),
      .oneWeekday(weekday: 5, lock: .init(23, 40)), .goBack(lock: .init(23, 10)),
    ]
    var friend = StandInFriends.some(1)[0]
    friend.name = "Sam"
    var late = base
    late.nights = [
      NightRecord(
        night: base.night.adding(-1, in: base.calendar),
        planned: Span(
          lock: base.now.addingTimeInterval(-9 * 3600), unlock: base.now.addingTimeInterval(-60)),
        start: .late(minutes: 14), end: .onTime, version: 1)
    ]
    var noTasks = base
    noTasks.facts[.drinksCoffeeLate] = nil
    noTasks.facts[.leavesHome] = nil
    noTasks.plan = Plan(lines: [], from: .typed)
    var coffeeUnknown = base
    coffeeUnknown.facts[.drinksCoffeeLate] = nil
    var list = [context(base), context(late), context(noTasks), context(coffeeUnknown)]
    var notLeaving = base
    notLeaving.facts[.leavesHome] = nil
    var sleepy = base
    sleepy.facts[.fallsAsleepInDay] = Fact(true, source: .told, asOf: base.now)
    var unasked = context(base)
    unasked.health = .notAsked
    list += [context(notLeaving), context(rich(time, night, slept: 250))]
    var going = base
    going.facts[.planAsks] = Fact(
      [.sooner, .asFarAsItGoes, .keptEightWeeks, .mornings, .unlockedOften], source: .told,
      asOf: base.now)
    going.facts[.awake] = Fact(.init(7), source: .told, asOf: base.now)
    going.facts[.awakeWeekend] = Fact(.init(9), source: .told, asOf: base.now)
    var earlyStart = base
    earlyStart.own[.alarm] = AlarmChoices(once: .init(base.night, .init(5)))
    list += [context(sleepy), unasked, context(going), context(earlyStart)]
    list += connected(base, time, night).map { context($0) }
    list += TestsAndGaps.worlds(base).map { context($0) }
    list += states.map { context(rich(time, night, state: $0)) }
    list += offers.map { context(rich(time, night, offer: $0)) }
    list += [
      context(base, .goToBed(friend, mayLock: true)),
      context(base, .turnIn(friend, at: .init(23), mayAccept: true)),
      context(base, .gave(friend, window: "Orbit")),
    ]
    return list
  }

  private static func connected(_ base: Snapshot, _ time: TimeOfDay, _ night: Night) -> [Snapshot] {
    var said = base
    said.own[OwnKey<Bool>("signsNotAsked")] = true
    said.own[OwnKey<Bool>("startsEarlyOften")] = true
    said.allowed[.notifications] = nil
    var paused = rich(time, night, state: .paused(.chosen, until: nil))
    paused.nights = [
      NightRecord(
        night: night.adding(-20, in: paused.calendar), planned: nil, start: .onTime, end: .onTime,
        version: 1)
    ]
    var ill = base
    ill.situation = .ill
    ill.planHistory = [
      PlanEvent(at: base.now.addingTimeInterval(-10 * 86_400), what: .situation(.ill, true))
    ]
    return [said, paused, ill]
  }

  private static func gather() -> [Seen] {
    var seen: [Seen] = []
    var done: Set<String> = []
    let nights = [
      Night(year: 2026, month: 12, day: 23), Night(year: 2026, month: 12, day: 25),
      Night(year: 2026, month: 12, day: 26),
      Night(year: 2026, month: 12, day: 27), Night(year: 2027, month: 3, day: 10),
    ]
    for night in nights {
      for minutes in stride(from: 0, to: 1440, by: 20) {
        for context in worlds(night, TimeOfDay(minutes: minutes + 5)) {
          for recipe in Recipe.all {
            // A notification can be planned for days ahead.
            let ahead = recipe.surfaces.contains(.notification)
            var context = context
            var message = recipe.message(in: context)
            if message == nil, ahead {
              context.day = context.day.adding(2, in: context.calendar)
              message = recipe.message(in: context)
            }
            guard let message else { continue }
            // Lines and cards count only while they're showing.
            guard ahead || recipe.surfaces.contains(.friend) || message.shows.contains(context.now)
            else { continue }
            let key = "\(recipe.id) \(message.title.text) \(message.detail?.text ?? "")"
            if done.insert("\(key) \(minutes)").inserted {
              seen.append(Seen(recipe: recipe, message: message, context: context))
            }
          }
        }
      }
    }
    return seen
  }

  @Test func everyRecipeFiresSomewhere() {
    let fired = Set(Self.seen.map(\.recipe.id))
    #expect(Recipe.all.map(\.id).filter { !fired.contains($0) } == [])
    #expect(Set(Recipe.all.map(\.id)).count == Recipe.all.count, "ids are unique")
  }

  /// Home draws a question or a card as one line, and a tap opens its page. Only the coffee card's
  /// buttons are on Home itself. So whatever wants an answer must open a page other than Home.
  @Test func whatWantsAnAnswerDoesntOpenHomeAgain() {
    for each in Self.seen where !each.recipe.surfaces.isDisjoint(with: [.card, .question]) {
      let wants = each.recipe.surfaces.contains(.question) || !each.message.buttons.isEmpty
      guard wants, each.recipe.id != "coffee-card" else { continue }
      #expect(each.message.opens != MessagePage.tonight.id, "\(each.recipe.id)")
    }
  }

  @Test func everySentencePassesTheWordingCheck() {
    for each in Self.seen {
      var said = [(each.message.title, Wording.Kind.title)]
      if let detail = each.message.detail { said.append((detail, .detail)) }
      said += each.message.buttons.map { ($0.label, .button) }
      for (phrase, kind) in said {
        let problems = Wording.problems(phrase.text, as: kind)
        #expect(problems == [], "\(each.recipe.id): \(phrase.text)")
      }
      #expect(each.message.buttons.count <= 2)
    }
  }

  @Test func everyLineIsStillTrueAnHourLate() {
    for each in Self.seen where !each.recipe.surfaces.isDisjoint(with: [.line, .card, .question]) {
      let title = each.message.title.text
      #expect(!Wording.goesStale(title), "\(each.recipe.id): \(title)")
      if title.contains("tomorrow") {
        // Still the same day when it's drawn an hour after its last moment.
        let calendar = each.context.calendar
        let last = each.message.shows.end.addingTimeInterval(3599)
        #expect(
          calendar.isDate(last, inSameDayAs: each.context.now), "\(each.recipe.id): \(title)")
      }
    }
  }

  @Test func everyRecipeHasAnOffSwitch() {
    // The lock's own state and faults are what someone relies on. iPhone's settings silence them.
    let onlyiPhone: Set = [
      "cannot-lock-line", "sleepy-by-day", "skipped", "paused", "away", "cant-sleep", "just-locked",
      "locked",
      "unlocked", "short-night", "last-hour", "lock-time", "cannot-lock", "not-checked",
      "locked-late",
    ]
    for recipe in Recipe.all {
      #expect((recipe.off == .onlyiPhone) == onlyiPhone.contains(recipe.id), "\(recipe.id)")
    }
    for each in Self.seen where each.recipe.off != .onlyiPhone {
      var history = each.context.history
      history.off = [each.recipe.off]
      var context = each.context
      context.history = history
      #expect(messenger(history).approved(each.recipe, context) == nil, "\(each.recipe.id)")
    }
  }

  @Test func nothingIsAskedOfferedOrSoldAtNight() {
    let never: Set<Message.Topic> = [.question, .suggestion, .windows, .test, .planChange]
    let asks = messenger()
    for each in Self.seen where each.context.isNight {
      if let approved = asks.approved(each.recipe, each.context),
        each.context.isNight(approved.message.shows.start)
      {
        #expect(approved.message.topics.isDisjoint(with: never), "\(each.recipe.id)")
      }
      #expect(asks.question(for: each.context.snapshot) == nil)
      #expect(asks.card(for: each.context.snapshot) == nil)
    }
  }

  /// The unlock time has passed and nothing has unlocked yet.
  @Test func anOverdueUnlockIsNeverCalledLocked() {
    for each in Self.seen {
      guard case .overdue = each.context.lock.state else { continue }
      #expect(!each.message.title.text.hasPrefix("Apps locked"), "\(each.recipe.id)")
    }
  }

  @Test func everyMessageSaysWhatItIsAbout() {
    for recipe in Recipe.all { #expect(!recipe.topics.isEmpty, "\(recipe.id)") }
  }

  @Test func noRecipeGetsPastTheSafetyCheck() {
    let check = SafetyCheck()
    for each in Self.seen {
      let now = each.context.now
      if let kept = check.check(each.message, for: .justTheLock, at: now) {
        var may: Set<Message.Topic> = [.lockTime, .lockFault, .reminder, .driving]
        // A friend's note, which they asked for.
        if each.recipe.surfaces.contains(.friend) {
          may.formUnion([.friends, .windows, .theyAsked])
        }
        #expect(kept.message.topics.isSubset(of: may), "\(each.recipe.id)")
      }
      for situation: Situation in [.justTheLock, .troubleSleeping, .newBaby] {
        guard let kept = check.check(each.message, for: situation, at: now) else { continue }
        let text = "\(kept.message.title.text) \(kept.message.detail?.text ?? "")"
        #expect(!text.contains("slept") && !text.contains("asleep"), "\(each.recipe.id): \(text)")
      }
    }
  }

  @Test func noLineSaysAFriendIsAwake() {
    for each in Self.seen where each.recipe.topics.contains(.friends) {
      let text = "\(each.message.title.text) \(each.message.detail?.text ?? "")".lowercased()
      for word in ["awake", "online", "active", "last seen", "seen", "asleep", "still up", "ago"] {
        #expect(!text.contains(word))
      }
    }
  }
}
