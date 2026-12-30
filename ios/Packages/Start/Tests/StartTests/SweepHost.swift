import Foundation
import Promises
import Proof
import ScreenCheck
import StageRules

/// How things stand, and who answers a tap: the app's own host on a made-up iPhone, or nobody for a
/// made-up moment, where only what's drawn before the answer is checked.
@MainActor struct World {
  let name: String
  let made: Snapshot
  let person: Someone?

  var now: Snapshot { person?.host.snapshot() ?? made }

  /// Carries out what a tap sent, and returns what iPhone said back.
  func carry(_ steps: [PageStep], refusing: Bool = false) async -> [PageInput] {
    guard let person, let host = person.host else { return [] }
    person.iPhone.set { $0.refuses = refusing }
    defer { person.iPhone.set { $0.refuses = false } }
    var answers: [PageInput] = []
    for part in Walk.parts(of: steps) {
      switch steps[part.lowerBound] {
      case .go, .back, .close, .fade: continue
      case .send: answers += await host.carryOut(together: Array(steps[part]))
      default:
        if let answer = await host.carryOut(steps[part.lowerBound]) { answers.append(answer) }
      }
    }
    await host.settled()
    host.toOpen = nil
    return answers
  }

  private static func someone(allowing: Bool = false) -> Someone {
    let person = Someone()
    person.hasDoors = true
    if allowing { person.iPhone.set { $0.notificationsAllowed = true } }
    return person
  }

  /// Set up, then left to a time of day.
  private static func living(_ name: String, _ hours: Double, allowing: Bool = true) async -> World
  {
    let person = someone(allowing: allowing)
    await person.setUpAtOnce()
    person.wait(until: person.now + hours * 3600)
    await person.front()
    return World(name: name, made: person.host.snapshot(), person: person)
  }

  /// Setup, stopped at each of its pages from the first to the last.
  static func starting() async -> [World] {
    var worlds: [World] = []
    var seen: Set<PageID> = []
    for taps in 0..<Someone.wholeSetup.count {
      let person = someone()
      await person.launch()
      for input in Someone.wholeSetup.prefix(taps) { await person.act(input) }
      guard seen.insert(person.pageID).inserted else { continue }
      let name = "setup, \(person.pageID.rawValue)"
      worlds.append(World(name: name, made: person.host.snapshot(), person: person))
    }
    return worlds
  }

  /// The states people are in. Set up at 8 in the evening of a Tuesday.
  static func all() async -> [World] {
    var worlds: [World] = []
    for (name, hours) in [
      ("evening", 0.5), ("locked", 4), ("awake at night", 7), ("morning", 11.5), ("by day", 19),
      ("Sunday", 119),
    ] {
      worlds.append(await living(name, hours))
    }
    worlds.append(await living("nothing allowed", 19, allowing: false))
    // Nobody answers these, so a few people's are enough.
    for moment in Pages.moments
    where moment.night == 0
      && ["loses-track", "shift-worker", "insomnia", "far-friend"].contains(
        where: moment.name.hasPrefix)
    {
      worlds.append(World(name: moment.name, made: moment.now, person: nil))
    }
    return worlds
  }
}
