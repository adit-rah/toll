import AllPages
import Foundation
import Pages
import Promises
import ScreenCheck
import SetupPages
import StageRules
import Testing

struct Fault: Sendable {
  let rank: Int
  let page: String
  let control: String
  let what: String
}

struct Found {
  var faults: [String: Fault] = [:]
  var pages: Set<String> = []
  var states = 0
  var answered: Set<String> = []
  var still: Set<String> = []
  var unanswered: Set<String> = []
  var turning: Set<String> = []

  mutating func add(_ rank: Int, _ page: PageID, _ control: String, _ what: String) {
    let key = "\(rank) \(page.rawValue) \(control.prefix { $0 != "/" })"
    if faults[key] == nil {
      faults[key] = Fault(rank: rank, page: page.rawValue, control: control, what: what)
    }
  }
}

private func turns(_ steps: [PageStep]) -> Bool {
  steps.contains {
    switch $0 {
    case .go, .back, .close: true
    default: false
    }
  }
}

private func isForFriends(_ step: PageStep) -> Bool {
  if case .send(.friends) = step { true } else { false }
}

/// Whether iPhone can say no to it. A picker that's closed was closed by the person.
private func saidNo(_ answer: PageInput) -> Bool {
  guard case .answered(let question, _) = answer else { return false }
  return ![.chooseApps, .chooseAlwaysOpen, .chooseContact, .pay, .widgetGallery, .systemSettings]
    .contains(question)
}

/// One page in one world, and taps on it that may come before each other's answers.
@MainActor private struct Held<F: Feature> {
  let id: PageID
  let world: World
  var state: F.State
  var stage = Between()
  /// The page a tap left, for as long as one waits.
  var kept: Page?
  var sent: [[PageStep]] = []
  let holding: Bool
  /// Read once, and again only after something has been carried out: the host takes a moment.
  var now: Snapshot

  init(id: PageID, world: World, state: F.State, holding: Bool, now: Snapshot? = nil) {
    (self.id, self.world, self.state, self.holding) = (id, world, state, holding)
    self.now = now ?? world.now
  }

  var newest: Page { F.page(id, state, now) }
  var shown: Page { holding && stage.holds ? kept ?? newest : newest }

  /// False when the tap leaves the page.
  mutating func tap(_ input: PageInput) -> Bool {
    let drawn = shown
    let steps = F.tap(input, on: id, &state, now)
    if turns(steps) { return false }
    let next = newest
    kept = stage.tapped(drawn, input, steps, newest: next, token: sent.count)
    sent.append(steps)
    return true
  }

  /// Answers the taps in this order, with whatever iPhone's answers send after them.
  mutating func answer(_ order: [Int], refusing: Bool = false) async -> (
    left: Bool, questions: [PageInput], more: [PageStep]
  ) {
    var questions: [PageInput] = []
    var more: [PageStep] = []
    for token in order {
      var waiting = await world.carry(sent[token], refusing: refusing)
      for _ in 0..<3 where !waiting.isEmpty {
        let answer = waiting.removeFirst()
        questions.append(answer)
        now = world.now
        let steps = F.tap(answer, on: id, &state, now)
        more += steps
        if turns(steps) { return (true, questions, more) }
        waiting += await world.carry(steps, refusing: refusing)
      }
      now = world.now
      stage.answered(token)
    }
    return (false, questions, more)
  }
}

/// One tap: the page before, shown and after. Returns where it left things, if something answered.
@MainActor private func judge<F: Feature>(
  _ feature: F.Type, _ held: Held<F>, _ input: PageInput, _ found: inout Found
) async -> F.State? {
  var held = held
  let (id, control) = (held.id, touched(input))
  let name = "\(id.rawValue): \(control)"
  let start = held.state
  let before = held.shown
  guard held.tap(input) else {
    found.turning.insert(name)
    return nil
  }
  let (shown, newest) = (held.shown, held.newest)
  // This made-up iPhone has no friends part.
  if held.sent[0].contains(where: isForFriends) {
    found.unanswered.insert(name)
    check(input, before, shown, newest, id, &found)
    return nil
  }
  let answer = await held.answer([0])
  if answer.left {
    found.turning.insert(name)
    return nil
  }
  let after = held.newest
  found.answered.insert(name)
  if after == before, held.sent[0].contains(where: { if case .send = $0 { true } else { false } }) {
    found.still.insert("\(name) (\(held.sent[0]))".prefix(110).description)
  }
  check(input, before, shown, after, id, &found)
  if shown != before, shown != after {
    for fault in between(before.items, shown.items, after.items)
    where !(fault.item == control && after.items[control] == nil) {
      let jumps = fault.what.hasPrefix("place") || fault.what.hasPrefix("goes")
      found.add(jumps ? 0 : 2, id, fault.item, "tap \(control): \(fault.what)")
    }
  }
  // Drawn again a moment later, it's what the answer brought.
  await held.world.person.host.settled()
  held.now = held.world.now
  let later = held.newest
  if later != after {
    for fault in between(after.items, later.items, after.items) {
      found.add(2, id, fault.item, "changes after the answer: \(fault.what)")
    }
  }
  if answer.questions.contains(where: saidNo) {
    var no = Held<F>(id: id, world: held.world, state: start, holding: held.holding)
    let was = no.shown
    guard no.tap(input) else { return held.state }
    let refused = await no.answer([0], refusing: true)
    let left = no.newest
    let turnsItself = if case .tap = input { false } else { true }
    if turnsItself, let stays = left.items[control], let old = was.items[control], stays != old {
      found.add(1, id, control, "refused, it stays \(stays) and was \(old)")
    } else if left == was, !refused.left, refused.more.isEmpty {
      let words = "\(left.title?.text ?? "") \(left.lead?.text ?? "") \(left.items)"
      let says = [" off", "Off", "can’t", "isn’t", "won’t", "Settings"].contains(
        where: words.contains)
      found.add(says ? 4 : 3, id, control, "refused; the page says \(says ? "it" : "nothing")")
    }
  }
  return held.state
}

/// The control shows what was asked, between the touch and the answer.
private func check(
  _ input: PageInput, _ one: Page, _ two: Page, _ three: Page, _ page: PageID, _ found: inout Found
) {
  if one == three { return }
  let (before, shown, after) = (one.items, two.items, three.items)
  let key = touched(input)
  // A tapped row may say something new once it's answered. Its end may not wait.
  let watched: ([String: String]?) -> [String: String]? = {
    if case .tap = input { $0?.filter { $0.key == "end" } } else { $0 }
  }
  if let was = watched(before[key]), let will = watched(after[key]), was != will,
    watched(shown[key]) == was
  {
    found.add(1, page, key, "doesn't turn: it'll be \(will)")
  }
}

/// Taps that don't cost anything, made before the first is answered.
@MainActor private func quickly<F: Feature>(
  _ feature: F.Type, _ start: Held<F>, _ found: inout Found
) async {
  let taps = start.shown.taps(at: start.now.now)
  let cheap = taps.filter {
    switch $0 {
    case .toggle, .choose, .step: true
    case .tap(let id): start.shown.items[id]?["end"]?.hasPrefix("tick") == true
    default: false
    }
  }
  var runs: [(name: String, taps: [PageInput], order: [Int])] = []
  if let first = cheap.first {
    switch first {
    case .step: runs.append(("three", [first, first, first], [0, 1, 2]))
    case .toggle(let id, let on):
      runs.append(("twice", [first, .toggle(id, !on)], [0, 1]))
    default: runs.append(("twice", [first, first], [0, 1]))
    }
  }
  let others = cheap.filter { touched($0) != cheap.first.map(touched) }
  if let first = cheap.first, let second = others.first {
    runs += [
      ("two", [first, second], [0, 1]), ("two, answered backwards", [first, second], [1, 0]),
    ]
  }
  for run in runs {
    var held = Held<F>(id: start.id, world: start.world, state: start.state, holding: start.holding)
    let before = held.shown
    guard run.taps.allSatisfy({ held.tap($0) }) else { continue }
    let shown = held.shown
    guard !held.sent.joined().contains(where: isForFriends) else {
      continue
    }
    guard await !held.answer(run.order).left else { continue }
    let after = held.newest
    // Put back, so that the next run starts where this one did.
    for case .toggle(let id, let on) in run.taps.reversed() where run.name != "twice" {
      var back = Held<F>(id: held.id, world: held.world, state: held.state, holding: held.holding)
      if back.tap(.toggle(id, !on)) { _ = await back.answer([0]) }
    }
    guard shown != before, shown != after else { continue }
    for fault in between(before.items, shown.items, after.items) {
      found.add(2, start.id, fault.item, "\(run.name) quick taps: \(fault.what)")
    }
  }
}

/// Every tap on every page of one feature, in every world. `holding` is off to show what a stage that
/// draws the newest page would.
@MainActor private func sweep<F: Feature>(
  _ feature: F.Type, _ worlds: [World], holding: Bool, _ found: inout Found
) async {
  // One state for each set of controls a page offers, as they stand: a tick counts.
  var judged: [PageID: Set<String>] = [:]
  for world in worlds {
    let now = world.now
    for (id, state) in EveryPage(feature, at: now).reached {
      let held = Held<F>(id: id, world: world, state: state, holding: holding, now: now)
      let before = held.shown
      found.pages.insert(id.rawValue)
      let taps = before.taps(at: now.now)
      let ends = before.items.compactMap { item in item.value["end"].map { "\(item.key) \($0)" } }
      guard judged[id, default: []].insert("\(taps) \(ends.sorted())").inserted else { continue }
      found.states += 1
      for input in taps {
        // Deleting everything would leave nothing to sweep.
        if "\(input)".contains("delete") || "\(input)".contains("erase") { continue }
        let left = await judge(feature, held, input, &found)
        // And turned back, from where that left things.
        guard let left, case .toggle(let row, let on) = input else { continue }
        let back = Held<F>(id: id, world: world, state: left, holding: holding)
        _ = await judge(feature, back, .toggle(row, !on), &found)
      }
      await quickly(feature, held, &found)
    }
  }
}

@MainActor private func everywhere(holding: Bool) async -> Found {
  var found = Found()
  let worlds = await World.all()
  await sweep(Setup.self, await World.starting(), holding: holding, &found)
  for feature in AllPages.features {
    await sweep(feature, worlds, holding: holding, &found)
  }
  return found
}

private func report(_ found: Found) {
  print("SWEEP pages \(found.pages.count) states \(found.states)")
  print("SWEEP answered \(found.answered.count), turning only \(found.turning.count)")
  let never = found.unanswered.subtracting(found.answered).subtracting(found.turning)
  print("SWEEP never answered \(never.count): \(never.sorted().joined(separator: "; "))")
  print("SWEEP sent and nothing changed: \(found.still.sorted().joined(separator: "; "))")
  for fault in found.faults.values.sorted(by: {
    ($0.rank, $0.page, $0.control) < ($1.rank, $1.page, $1.control)
  }) {
    print("FAULT \(fault.rank) | \(fault.page) | \(fault.control) | \(fault.what.prefix(200))")
  }
}

@Suite @MainActor struct SweepTests {
  @Test func itSeesTheSwitchThatJumped() async {
    var found = Found()
    await sweep(Setup.self, await World.starting(), holding: false, &found)
    #expect(found.faults.values.contains { $0.rank < 4 && $0.control == "goOutside" })
  }

  /// `SWEEP_WITHOUT_RULE=1` lists what would be seen if the newest page were drawn at once.
  @Test func everyControlBetweenTheTouchAndItsAnswer() async {
    let began = Date()
    let without = ProcessInfo.processInfo.environment["SWEEP_WITHOUT_RULE"] != nil
    let found = await everywhere(holding: !without)
    print("SWEEP seconds \(Int(Date().timeIntervalSince(began)))")
    report(found)
    // Rank 4 is a refusal the page already explains.
    #expect(without || found.faults.values.allSatisfy { $0.rank == 4 })
  }
}
