import AllPages
import Foundation
import Pages
import Promises
import ScreenCheck
import SetupPages
import StageRules
import Testing

/// What a finger can do on every page of the app, in every state someone is in.
@MainActor @Suite(.serialized) struct ControlsBreakerTests {
  private func turns(_ steps: [PageStep]) -> Bool {
    steps.contains {
      switch $0 {
      case .go, .back, .close: true
      default: false
      }
    }
  }

  private func controls<F: Feature>(
    _ feature: F.Type, _ world: World, _ missing: inout Set<String>, _ held: inout Set<String>
  ) {
    let now = world.now
    for (id, state) in EveryPage(feature, at: now).reached {
      let page = F.page(id, state, now)
      let bare = Page(page.id, page.layout, title: page.title)
      let known = Controls(page).changed(since: Controls(bare))
      for input in page.taps(at: now.now) {
        if let one = Controls.id(of: input), !known.contains(one) {
          missing.insert("\(id.rawValue): \(input)")
        }
        var after = state
        let steps = F.tap(input, on: id, &after, now)
        let isOut = steps.contains {
          guard case .send(.lock(let command)) = $0 else { return false }
          return switch command {
          case .unlock(.urgent), .unlockForHelp, .imUp: true
          default: false
          }
        }
        guard isOut else { continue }
        var between = Between()
        for _ in 0..<3 where between.start(input, steps, at: .now) == nil {
          held.insert("\(id.rawValue): \(input)")
        }
      }
    }
  }

  @Test func everythingThatCanBeTappedIsKnownAndNoWayOutIsHeldBack() async {
    var (missing, held): (Set<String>, Set<String>) = ([], [])
    // Four of the lived-in states, for the same reason.
    var worlds = await World.starting()
    for (name, hours) in [("evening", 0.5), ("locked", 4), ("morning", 11.5), ("Sunday", 119)] {
      worlds.append(await World.living(name, hours))
    }
    for world in worlds {
      for feature in AllPages.features { controls(feature, world, &missing, &held) }
    }
    #expect(missing.isEmpty, "\(missing)")
    #expect(held.isEmpty, "\(held)")
  }

  private func isOwn(_ step: PageStep) -> Bool {
    if case .send(.own) = step { true } else { false }
  }

  /// The second of two taps asks for the same thing whether or not the first has been answered.
  private func quickly<F: Feature>(
    _ feature: F.Type, _ world: World, _ seen: inout Set<String>, _ faults: inout Set<String>
  ) async {
    for (id, state) in EveryPage(feature, at: world.now).reached {
      var now = world.now
      let taps = F.page(id, state, now).taps(at: now.now)
      guard seen.insert("\(id.rawValue) \(taps)").inserted else { continue }
      for first in taps where !"\(first)".contains("delete") {
        now = world.now
        var after = state
        let sent = F.tap(first, on: id, &after, now)
        guard !turns(sent), sent.contains(where: { if case .send = $0 { true } else { false } })
        else { continue }
        _ = await world.carry(sent)
        let answered = world.now
        let next = F.page(id, after, answered).taps(at: answered.now)
        var seconds = taps.filter(next.contains)
        if case .toggle(let row, let on) = first { seconds.append(.toggle(row, !on)) }
        for second in seconds {
          // What may only be tapped once is held back by the stage.
          if second == first, sent.isOnce { continue }
          var (one, two) = (after, after)
          // Setup writes down where they are with whichever tap comes next, and that may be twice.
          let quick = F.tap(second, on: id, &one, now).filter { !isOwn($0) }
          let slow = F.tap(second, on: id, &two, answered).filter { !isOwn($0) }
          if quick != slow {
            faults.insert("\(id.rawValue): \(first), \(second): quick \(quick) slow \(slow)")
          }
        }
      }
    }
  }

  @Test func aSecondTapDoesntDependOnTheFirstBeingDone() async {
    var (seen, faults): (Set<String>, Set<String>) = ([], [])
    // The first of setup's states only, so that the file stays under a minute.
    for world in await World.starting().prefix(1) {
      await quickly(Setup.self, world, &seen, &faults)
    }
    for world in [await World.living("evening", 0.5)] {
      for feature in AllPages.features { await quickly(feature, world, &seen, &faults) }
    }
    #expect(faults.isEmpty, "\(faults)")
  }

  /// Held until it can't go further, and one more: the number stands, and so does everything else.
  @Test(arguments: [-1, 1]) func aHeldStepperStopsAtItsLimit(_ way: Int) async {
    func steppers(_ page: Page) -> [Stepper] {
      page.parts.flatMap { part -> [Stepper] in
        if case .steppers(let some) = part { some.filter(\.steps) } else { [] }
      }
    }
    func hold<F: Feature>(_ feature: F.Type, _ now: Snapshot) -> Int {
      var found = 0
      var seen: Set<String> = []
      // A single day's page is only opened once the days differ, and here it's walked before that.
      for (id, state) in EveryPage(feature, at: now).reached where id.rawValue != "setup-lock-day" {
        for one in steppers(F.page(id, state, now))
        where seen.insert("\(id.rawValue) \(one.id)").inserted {
          found += 1
          var after = state
          func can() -> Bool {
            let same = steppers(F.page(id, after, now)).first { $0.id == one.id }
            return same.map { way > 0 ? $0.canMore : $0.canLess } ?? false
          }
          var steps = 0
          while can(), steps < 400 {
            let before = after
            _ = F.tap(.step(one.id, way), on: id, &after, now)
            guard after != before else {
              Issue.record("\(id.rawValue) \(one.id) stands still after \(steps)")
              break
            }
            steps += 1
          }
          #expect(steps < 400, "\(id.rawValue) \(one.id) never ends")
          let last = F.page(id, after, now)
          _ = F.tap(.step(one.id, way), on: id, &after, now)
          #expect(F.page(id, after, now) == last, "\(id.rawValue) \(one.id) \(steps)")
        }
      }
      return found
    }
    var found = 0
    for world in await World.starting().prefix(1) { found += hold(Setup.self, world.now) }
    for world in [await World.living("evening", 0.5)] {
      for feature in AllPages.features { found += hold(feature, world.now) }
    }
    #expect(found > 2)
  }

  /// A tap is heard only from the page someone is on, and it's known by its name. One drawn under
  /// another page's name hears nothing at all.
  @Test func aPageIsDrawnUnderTheNameItWasOpenedBy() async {
    func other<F: Feature>(_ feature: F.Type, _ now: Snapshot) -> Set<String> {
      var found: Set<String> = []
      for (id, state) in EveryPage(feature, at: now).reached {
        let page = F.page(id, state, now)
        // Sunday's second page isn't in the first Sunday's review, so nobody is on it then.
        if page.id != id, id.rawValue != "sunday-week" {
          found.insert(
            "\(id.rawValue) as \(page.id.rawValue), taps \(page.taps(at: now.now).count)")
        }
      }
      return found
    }
    var found: Set<String> = []
    for world in await World.starting() + World.all() {
      for feature in AllPages.features { found.formUnion(other(feature, world.now)) }
    }
    #expect(found.isEmpty, "\(found.sorted())")
  }
}
