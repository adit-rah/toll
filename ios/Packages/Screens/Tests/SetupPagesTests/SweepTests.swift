import AllPages
import Foundation
import Promises
import ScreenCheck
import SetupPages
import StageRules
import Testing

struct Fault: Sendable {
  let rank: Int
  let page: String
  let control: String
  let kind: String
  let what: String
  let world: String
}

struct Found: Sendable {
  var faults: [String: Fault] = [:]
  var pages: Set<String> = []
  var states = 0
  var judged: Set<String> = []
  var unanswered: Set<String> = []
  var turning: Set<String> = []

  mutating func add(
    _ rank: Int, _ page: PageID, _ control: String, _ kind: String,
    _ what: String, _ world: String
  ) {
    let key = "\(page.rawValue) \(control.prefix { $0 != "/" }) \(kind)"
    if faults[key] == nil {
      faults[key] = Fault(
        rank: rank, page: page.rawValue, control: control, kind: kind, what: what, world: world)
    }
  }

  mutating func merge(_ other: Found) {
    for (key, fault) in other.faults where faults[key] == nil { faults[key] = fault }
    pages.formUnion(other.pages)
    states += other.states
    judged.formUnion(other.judged)
    unanswered.formUnion(other.unanswered)
    turning.formUnion(other.turning)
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

/// One tap: the page before, shown and after. Returns where it left things, if anything answered.
private func judge<F: Feature>(
  _ feature: F.Type, _ id: PageID, _ state: F.State, _ input: PageInput, _ world: World,
  holding: Bool, _ found: inout Found
) async -> (state: F.State, world: World)? {
  let before = F.page(id, state, world.now)
  let control = touched(input)
  let name = "\(id.rawValue): \(control)"
  var next = state
  let steps = F.tap(input, on: id, &next, world.now)
  if turns(steps) {
    found.turning.insert(name)
    return nil
  }
  var stage = Between()
  let newest = F.page(id, next, world.now)
  stage.tapped(before, input, steps, newest: newest, token: 1)
  let shown = (holding ? stage.page(newest) : newest) ?? newest
  guard let (answered, answers) = await world.carrying(steps, granted: true) else {
    found.unanswered.insert(name)
    check(input, before, shown, newest, id, world, &found)
    return nil
  }
  // What iPhone answered may send more, which has to be carried out too.
  var end = next
  var last = answered
  for answer in answers {
    let more = F.tap(answer, on: id, &end, last.now)
    if turns(more) {
      found.turning.insert(name)
      return nil
    }
    guard let (on, _) = await last.carrying(more, granted: true) else {
      found.unanswered.insert(name)
      return nil
    }
    last = on
  }
  let after = F.page(id, end, last.now)
  found.judged.insert(name)
  check(input, before, shown, after, id, world, &found)
  // A page that shows the one before or the one after holds nothing that's on neither.
  if shown != before, shown != after {
    for fault in between(before.items, shown.items, after.items)
    where !(fault.item == control && after.items[control] == nil) {
      let jumps = fault.what.hasPrefix("place") || fault.what.hasPrefix("goes")
      found.add(
        jumps ? 0 : 2, id, fault.item, jumps ? "jumps" : "half way",
        "tap \(control): \(fault.what)", world.name)
    }
  }
  // Said no to.
  if answers.contains(where: saidNo),
    let (refused, noes) = await world.carrying(steps, granted: false)
  {
    var back = next
    var follows: [PageStep] = []
    for answer in noes { follows += F.tap(answer, on: id, &back, refused.now) }
    let left = F.page(id, back, refused.now)
    let was = before.items[control]
    let stays = left.items[control]
    let turnsItself = if case .tap = input { false } else { true }
    if turnsItself, stays != was, was != nil, stays != nil {
      found.add(
        1, id, control, "stays after no", "refused, it stays \(stays ?? [:]), was \(was ?? [:])",
        world.name)
    } else if left == before, follows.isEmpty {
      // Does the page already say what's off?
      let words =
        "\(left.title?.text ?? "") | \(left.lead?.text ?? "") | "
        + left.items.sorted { $0.key < $1.key }.compactMap { $0.value["all"] ?? $0.value["detail"] }
        .joined(separator: " ")
      let says = [" off", "Off", "can’t", "isn’t", "won’t", "Settings"].contains {
        words.contains($0)
      }
      found.add(
        says ? 4 : 3, id, control, "silent no",
        says ? "the page already says it" : "nothing says why: \(words.prefix(160))", world.name)
    }
  }
  return (end, last)
}

/// Whether iPhone can say no to it. A picker that's closed was closed by the person.
private func saidNo(_ answer: PageInput) -> Bool {
  guard case .answered(let question, _) = answer else { return false }
  return ![.chooseApps, .chooseAlwaysOpen, .chooseContact, .pay, .widgetGallery, .systemSettings]
    .contains(question)
}

/// Every tap on every page of one feature, in every world. `holding` is off to prove the sweep sees
/// what a stage that draws the newest page would show.
private func sweep<F: Feature>(_ feature: F.Type, _ worlds: [World], holding: Bool) async -> Found {
  var found = Found()
  var drawn: [PageID: [Page]] = [:]
  var lockDrawn: [PageID: [Page]] = [:]
  for world in worlds
  where !["new phone", "setup, plan not started"].contains(world.name) || feature == Setup.self {
    for (id, state) in EveryPage(feature, at: world.now).reached {
      let before = F.page(id, state, world.now)
      found.pages.insert(id.rawValue)
      // A page judged once isn't judged again; over the real lock the answers differ.
      let real = world.box != nil
      guard !(real ? lockDrawn : drawn)[id, default: []].contains(before) else { continue }
      if real {
        lockDrawn[id, default: []].append(before)
      } else {
        drawn[id, default: []].append(before)
      }
      found.states += 1
      for input in before.taps(at: world.now.now) {
        guard let left = await judge(feature, id, state, input, world, holding: holding, &found)
        else { continue }
        // And turned back, from where that left things.
        guard case .toggle(let row, let on) = input else { continue }
        _ = await judge(
          feature, id, left.state, .toggle(row, !on), left.world, holding: holding, &found)
      }
      await twice(feature, id, state, before, world, &found)
    }
  }
  return found
}

/// The control shows what was asked, between the touch and the answer.
private func check(
  _ input: PageInput, _ one: Page, _ two: Page, _ three: Page,
  _ page: PageID, _ world: World, _ found: inout Found
) {
  // Unchanged by the answer too, and there's nothing it should have shown.
  if one == three { return }
  let (before, shown, after) = (one.items, two.items, three.items)
  let key = touched(input)
  func fault(_ what: String) {
    found.add(1, page, key, "doesn't turn", what, world.name)
  }
  switch input {
  case .toggle(let id, let on):
    let end = shown["row \(id)"]?["end"] ?? ""
    if after[key]?["end"]?.contains("\(on)") == true, !end.contains("\(on)") {
      fault("asked for \(on), shows \(end)")
    }
  case .choose(let id, let choice):
    let now = shown[key]?["chosen"] ?? ""
    let will = after[key]?["chosen"] ?? ""
    if will.contains(choice) != (before[key]?["chosen"] ?? "").contains(choice),
      now.contains(choice) != will.contains(choice)
    {
      fault("chose \(id)/\(choice), shows \(now), answer \(will)")
    }
  case .time, .day, .type:
    guard let want = asked(input), after[want.item]?[want.attribute] == want.value,
      shown[want.item]?[want.attribute] != want.value
    else { return }
    fault("asked for \(want.value), shows \(shown[want.item]?[want.attribute] ?? "nothing")")
  case .step, .tap, .move:
    // A tick or a number that the answer changes and the page between doesn't.
    let part = if case .step = input { "all" } else { "end" }
    if let will = after[key]?[part], let was = before[key]?[part], will != was,
      shown[key]?[part] == was
    {
      fault("the answer makes it \(will.prefix(60)), shows the old one")
    }
  default: break
  }
}

/// Two taps before the first is answered: the same switch twice, and two side by side.
private func twice<F: Feature>(
  _ feature: F.Type, _ id: PageID, _ state: F.State, _ before: Page, _ world: World,
  _ found: inout Found
) async {
  let switches = before.taps(at: world.now.now).filter {
    if case .toggle = $0 { true } else { false }
  }
  guard case .toggle(let first, let on)? = switches.first else { return }
  var pairs = [[PageInput.toggle(first, on), .toggle(first, !on)]]
  if switches.count > 1 { pairs.append(Array(switches.prefix(2))) }
  for pair in pairs {
    var stage = Between()
    var next = state
    var drawn = before
    var sent: [PageStep] = []
    for (token, input) in pair.enumerated() {
      let steps = F.tap(input, on: id, &next, world.now)
      if turns(steps) { return }
      sent += steps
      let newest = F.page(id, next, world.now)
      stage.tapped(drawn, input, steps, newest: newest, token: token)
      drawn = stage.page(newest) ?? newest
    }
    let what = pair[0] == .toggle(first, on) && pair[1] == .toggle(first, !on) ? "twice" : "two"
    guard let (answered, _) = await world.carrying(sent, granted: true) else { continue }
    let after = F.page(id, next, answered.now).items
    for fault in between(before.items, drawn.items, after) {
      found.add(2, id, fault.item, "half way, two taps", "\(what): \(fault.what)", world.name)
    }
    for case .toggle(let row, let wanted) in what == "twice" ? [pair[1]] : pair {
      let end = after["row \(row)"]?["end"] ?? ""
      let shown = drawn.items["row \(row)"]?["end"] ?? ""
      if end.contains("\(wanted)"), !shown.contains("\(wanted)") {
        found.add(1, id, "row \(row)", "two taps lost", "\(what): shows \(shown)", world.name)
      }
    }
    // Either answer first: the touched page stays until both are in.
    for order in [[0, 1], [1, 0]] {
      var copy = stage
      copy.answered(order[0])
      if copy.holds, copy.page(F.page(id, next, answered.now)) != drawn {
        found.add(2, id, "page", "moves on one answer", what, world.name)
      }
    }
  }
}

private func everywhere(holding: Bool) async -> Found {
  await withTaskGroup(of: (Int, Found).self) { group in
    for (index, feature) in AllPages.features.enumerated() {
      group.addTask { (index, await sweep(feature, await World.all(), holding: holding)) }
    }
    var all: [Int: Found] = [:]
    for await (index, found) in group { all[index] = found }
    var whole = Found()
    for (_, found) in all.sorted(by: { $0.key < $1.key }) { whole.merge(found) }
    return whole
  }
}

@Suite struct SweepTests {
  @Test func itSeesTheSwitchThatJumped() async {
    let found = await sweep(Setup.self, await World.all(), holding: false)
    let jumps = found.faults.values.filter { $0.control == "row goOutside" }
    for jump in found.faults.values.filter({
      $0.page == "first-plan" || $0.control.hasPrefix("row goOutside")
    }) { print("SEEN \(jump.page) \(jump.control): \(jump.what)") }
    #expect(!jumps.isEmpty)
  }

  @Test func everyControlBetweenTheTouchAndItsAnswer() async {
    let began = Date()
    let worlds = await World.all()
    let found = await everywhere(holding: true)
    print("SWEEP states of the world: \(worlds.map(\.name).joined(separator: "; "))")
    print("SWEEP worlds \(worlds.count) pages \(found.pages.count) states \(found.states)")
    print("SWEEP controls answered \(found.judged.count), turning only \(found.turning.count)")
    print("SWEEP seconds \(Int(Date().timeIntervalSince(began)))")
    let never = found.unanswered.subtracting(found.judged).sorted()
    print("SWEEP unanswered \(never.count): \(never.joined(separator: "; "))")
    for fault in found.faults.values.sorted(by: {
      ($0.rank, $0.page, $0.control) < ($1.rank, $1.page, $1.control)
    }) {
      print(
        "FAULT \(fault.rank) | \(fault.page) | \(fault.control) | \(fault.kind) | "
          + "\(fault.what.prefix(230)) | \(fault.world)")
    }
    // Rank 4 is a refusal the page already explains.
    #expect(found.faults.values.allSatisfy { $0.rank == 4 })
  }
}
