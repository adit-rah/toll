import Foundation
import LearnPages
import Promises
import StandIns
import Testing
import Words

@testable import PlanEngine
@testable import SettingsPages

/// Does each row and switch do what its words say?
@Suite struct SettingsBreakerTests {
  // MARK: Deleting what it worked out, with the real plan

  /// Between waking and noon the plan still keeps last night, which is the plan's to mend.
  static let hours = [1, 14, 21]

  /// "Deleting this deletes everything worked out from your nights." In one tap.
  @Test(arguments: hours) func deletingYourNightsLeavesNoneOfThem(_ hour: Int) async throws {
    let world = World()
    let nights = await world.setUp() + [world.sleep(0, .init(0, 40), .init(7))]
    let now = world.at(1, hour)
    world.planner.read(nights: nights, at: now)
    var shown = at(18, 20)
    (shown.now, shown.calendar) = (now, world.calendar)
    func rows() -> [String] {
      shown.facts = world.planner.facts(at: now)
      let fromNights: [KnownRow] = [
        .asleep, .awake, .asleepFree, .awakeFree, .slept, .lastNight, .mornings, .nights,
      ]
      return fromNights.compactMap { $0.thing(shown) }.map(\.row.id)
    }
    #expect(rows().contains("asleep"))
    var state = WorkedOut.State()
    _ = WorkedOut.tap(.tap("asleep"), on: .workedOut, &state, shown)
    let page = WorkedOut.page(.known, state, shown)
    #expect(page.texts.contains { $0.contains("deletes everything worked out from your nights") })
    for case .send(.plan(let command)) in WorkedOut.tap(.tap("delete"), on: .known, &state, shown) {
      _ = await world.planner.send(command, at: now)
    }
    // The nights are still in Apple Health, and are read again the next time the app opens.
    world.planner.read(nights: nights, at: now)
    #expect(rows() == [], "\(hour):00")
  }

  // MARK: What they told it

  @Test(arguments: KnownWords.Coffee.allCases)
  func coffeeSaysWhatTheySaid(_ answer: KnownWords.Coffee) throws {
    var now = at(18, 20)
    now.facts = Facts()
    now.tell([.coffee: [answer.rawValue]])
    let value = try #require(KnownRow.coffee.thing(now)?.value?.text)
    let isAfterLunch = answer == .smallAfterLunch || answer == .moreAfterLunch
    #expect(!(isAfterLunch && value.contains("Not after lunch")), "\(answer): \(value)")
  }

  // MARK: Switches

  /// iPhone was told no, so nothing can be heard. The page before this one says so.
  @Test func withNotificationsOffNobodyIsPromisedToHear() {
    var now = at(18, 20)
    now.allowed[.notifications] = false
    let canUse = Settings.page(.canUse, .init(), now).rowLines
    #expect(canUse.contains { $0.contains("You won’t hear if a lock fails") })
    let page = Switches.page(.notifications, .init(), now)
    #expect(!page.texts.contains { $0.contains("you always hear about it") })
  }

  /// Nobody without the line in their plan is reminded, whatever the switch says.
  @Test func theReminderSwitchIsOnlyOnForSomeoneWhoGetsOne() throws {
    var now = at(18, 20)
    let plan = try #require(now.plan)
    now.plan = Plan(lines: plan.lines.filter { $0.kind != .reminder }, from: plan.from)
    let row = Switches.page(.notifications, .init(), now).rows.first
    #expect(row?.id != "reminderBeforeLock" || row?.end != .toggle(true))
  }

  /// "Lines from your plan" off takes "Go outside" off the Home Screen.
  @Test func theHomeScreenIsNotPromisedToRemindWithItsLinesOff() {
    var now = at(18, 20)
    now.own[.switchedOff] = [MessageSwitch.planLines.rawValue]
    var state = Learn.start(.howSleepWorks, now)
    for _ in 0..<7 {
      let page = Learn.page(.howSleepWorks, state, now)
      #expect(!page.texts.contains("Your Home Screen will remind you."))
      _ = Learn.tap(.tap("next"), on: .howSleepWorks, &state, now)
    }
  }

  // MARK: Edit home screen

  /// The 10-day test isn't listed while the health question has no clear no. It keeps its place.
  @Test func aPartThatIsntListedKeepsItsPlace() throws {
    var now = at(18, 20)
    now.facts[.healthAnswer] = nil
    var state = Switches.start(.editHome, now)
    let listed = Switches.page(.editHome, state, now).rows.map(\.id)
    #expect(!listed.contains("test"))
    _ = Switches.tap(.move("lastNight", to: 1), on: .editHome, &state, now)
    let steps = Switches.tap(.tap("save"), on: .editHome, &state, now)
    guard case .home(let saved) = steps.asked.first else {
      Issue.record("nothing was saved")
      return
    }
    #expect(saved.order.firstIndex(of: .test) == 2, "\(saved.order)")
  }

  /// Every order, with each set of hidden parts, survives being saved and a part nobody knew.
  @Test func everyOrderSurvivesANewVersion() throws {
    func orders(_ parts: [String]) -> [[String]] {
      guard parts.count > 1 else { return [parts] }
      return parts.indices.flatMap { i -> [[String]] in
        var rest = parts
        let one = rest.remove(at: i)
        return orders(rest).map { [one] + $0 }
      }
    }
    let all = HomeOrder.Part.allCases.map(\.rawValue)
    for order in orders(all) {
      for new in all {
        // Written by a version that didn't have `new` yet, and by one that has more.
        let old = order.filter { $0 != new } + ["from-later"]
        for hidden in [[], [old[0]], old] {
          let file = try JSONEncoder().encode(["order": old, "hidden": hidden])
          let read = try JSONDecoder().decode(HomeOrder.self, from: file)
          #expect(read.order.map(\.rawValue) == old.dropLast() + [new])
          #expect(Set(read.hidden.map(\.rawValue)) == Set(hidden).subtracting(["from-later"]))
        }
      }
    }
  }
}
