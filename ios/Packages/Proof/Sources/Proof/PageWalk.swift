import Foundation
import Pages
import Promises
import Synchronization

public enum Pages {
  /// One moment to draw pages at. `night` tells the same moment on another night apart from this one.
  public struct Moment: Sendable {
    public let name: String
    public let night: Int
    public let now: Snapshot

    public init(_ name: String, night: Int = 0, _ now: Snapshot) {
      self.name = name
      self.night = night
      self.now = now
    }
  }

  public static let moments: [Moment] =
    Moments.named + numbered(Moments.nights)

  static func numbered(_ nights: [Snapshot]) -> [Moment] {
    nights.enumerated().map { Moment("same hour, night \($0 + 1)", night: $0 + 1, $1) }
  }

  /// Walks every feature from every page and state a tap can reach, at each moment.
  public static func check(_ features: [any Feature.Type], at moments: [Moment] = moments)
    -> [PageFault]
  {
    var walked = Walked()
    var drawn: [PageID] = []
    for feature in features {
      for page in feature.pages {
        if drawn.contains(page) { walked.add(.uniquePageIDs, page, "two features draw it") }
        drawn.append(page)
      }
    }
    walked.known = Set(drawn + [.tonight, .sleep, .friends, .settings])
    for moment in moments {
      for feature in features { walk(feature, moment, &walked) }
    }
    return walked.faults
  }
}

/// What a walk has found so far: the first moment a rule breaks on a page is enough.
struct Walked {
  var faults: [PageFault] = []
  private var seen: Set<String> = []
  /// Pages that exist. Nil when one feature is walked alone, and what it opens is listed instead.
  var known: Set<PageID>?
  var opens: Set<PageID> = []
  /// The pages drawn, and what a tap or a page over a tab sent the app.
  var shown: Set<PageID> = []
  var sent: [AppCommand] = []
  var pages = 0
  /// The order of controls on a night page, by page and the path that led there.
  var order: [String: [String]] = [:]

  mutating func add(_ rule: PageRule, _ page: PageID, _ what: @autoclosure () -> String) {
    guard seen.insert("\(rule.rawValue) \(page.rawValue)").inserted else { return }
    faults.append(PageFault(rule: rule, page: page, what: what()))
  }
}

private func walk<F: Feature>(_ feature: F.Type, _ moment: Pages.Moment, _ walked: inout Walked) {
  var walk = FeatureWalk<F>(moment: moment)
  walk.run(&walked)
}

/// One feature at many moments, on every core. No moment knows of another, so what's found is
/// gathered afterwards in their order. Nights are not like that, and are walked in turn.
private func sideBySide<F: Feature>(_ feature: F.Type, _ moments: [Pages.Moment]) -> Walked {
  let found = Mutex([Int: Walked]())
  DispatchQueue.concurrentPerform(iterations: moments.count) { index in
    var walked = Walked()
    walk(F.self, moments[index], &walked)
    found.withLock { $0[index] = walked }
  }
  var all = Walked()
  for (_, walked) in found.withLock({ $0 }).sorted(by: { $0.key < $1.key }) {
    for fault in walked.faults { all.add(fault.rule, fault.page, fault.what) }
    all.opens.formUnion(walked.opens)
    all.pages += walked.pages
  }
  return all
}

struct FeatureWalk<F: Feature> {
  let moment: Pages.Moment
  private var now: Snapshot { moment.now }
  private var queue: [(page: PageID, state: F.State, path: [PageInput])] = []
  private var visited: [PageID: [F.State]] = [:]
  private var leadsTo: [PageID: Set<PageID>] = [:]
  private var canLeave: Set<PageID> = []
  private let kept: Int
  /// Whether "back" is followed to the page it came from, with what was done on the one left.
  private let returns: Bool

  init(moment: Pages.Moment, statesKept: Int = Numbers.statesKeptPerPage, returns: Bool = false) {
    self.moment = moment
    kept = statesKept
    self.returns = returns
  }

  mutating func run(_ walked: inout Walked, from: [PageID] = F.pages) {
    for page in from { visit(page, F.start(page, now), []) }
    var next = 0
    while next < queue.count {
      let (id, state, path) = queue[next]
      next += 1
      draw(id, state, path, &walked)
    }
    walked.pages += queue.count

    var grew = true
    while grew {
      grew = false
      for (page, targets) in leadsTo
      where !canLeave.contains(page) && !targets.isDisjoint(with: canLeave) {
        canLeave.insert(page)
        grew = true
      }
    }
    for page in visited.keys where !canLeave.contains(page) {
      walked.add(.noDeadEnd, page, "no chain of taps gets out, at \(moment.name)")
    }
  }

  private mutating func visit(_ page: PageID, _ state: F.State, _ path: [PageInput]) {
    let states = visited[page, default: []]
    guard states.count < kept, !states.contains(state) else { return }
    visited[page, default: []].append(state)
    queue.append((page, state, path))
  }

  private func here(_ path: [PageInput]) -> String {
    "at \(moment.name)" + path.map { ", \($0)" }.joined()
  }

  private mutating func draw(
    _ id: PageID, _ state: F.State, _ path: [PageInput], _ walked: inout Walked
  ) {
    let page = F.page(id, state, now)
    walked.shown.insert(id)
    // A page that stands over a tab opens with it.
    if page.tab != nil, let over = page.over {
      if F.pages.contains(over) { visit(over, F.start(over, now), path) }
      walked.opens.insert(over)
    }
    if page.id != id { walked.add(.uniquePageIDs, id, "draws itself as \(page.id.rawValue)") }
    for (rule, what) in look(page, now) { walked.add(rule, id, "\(what), \(here(path))") }
    var out = page.wayOut != nil || page.tab != nil
    if out { canLeave.insert(id) }
    if moment.night > 0 {
      let key = "\(id.rawValue) \(path)"
      let controls = page.controls(at: now.now)
      if let before = walked.order[key], before != controls {
        walked.add(.nothingSwaps, id, "\(before) became \(controls) on another night")
      }
      walked.order[key] = controls
    }
    let buttons = ([page.corner, page.main].compactMap { $0 } + page.others)
    for input in page.taps(at: now.now) + [.leftAlone] {
      if tap(input, on: id, state, path, buttons, &walked) { out = true }
    }
    if !out {
      walked.add(.wayOut, id, "no cross, no arrow, no tab, no button that leaves, \(here(path))")
    }
  }

  /// True when it gets someone off this page.
  private mutating func tap(
    _ input: PageInput, on id: PageID, _ state: F.State, _ path: [PageInput],
    _ buttons: [PageButton],
    _ walked: inout Walked
  ) -> Bool {
    var after = state
    let steps = F.tap(input, on: id, &after, now)
    var out = false
    var shown = id
    for step in steps {
      switch step {
      case .go(let target):
        if F.pages.contains(target) {
          leadsTo[id, default: []].insert(target)
          visit(target, after, path + [input])
          shown = target
          if target != id, input != .leftAlone { out = true }
          continue
        }
        if let known = walked.known, !known.contains(target) {
          walked.add(
            .leadsSomewhere, id, "\(input) goes to \(target.rawValue), which nothing draws")
        } else {
          walked.opens.insert(target)
          canLeave.insert(id)
          out = true
        }
      case .back, .close:
        canLeave.insert(id)
        out = true
        if returns, step == .back {
          for (from, to) in leadsTo where to.contains(id) { visit(from, after, path + [input]) }
        }
      // Listening answers only when it can't, and stopping with what was heard.
      case .listen, .stopListening:
        if case .heard = input { break }
        for words in step == .listen ? [""] : ["", "Post the form. Call the bank."] {
          if tap(.heard(words), on: shown, after, path + [input], [], &walked) { out = true }
        }
      case .ask(let question):
        if now.lock.isNight, !isAskedFor(question, by: input, buttons, stayed: shown == id) {
          walked.add(.nothingNew, id, "\(input) asks for \(question), \(here(path))")
        }
        if case .answered = input { break }
        for answer in [true, false] {
          let answered = PageInput.answered(question, answer)
          if tap(answered, on: shown, after, path + [input], [], &walked) { out = true }
        }
      case .send(let command):
        walked.sent.append(command)
        if case .open(let page) = command { walked.opens.insert(page) }
        if healthForbids(command, now) {
          walked.add(.healthOffer, id, "\(input) sends \(command), \(here(path))")
        }
        if now.lock.isNight, isCostly(command) {
          walked.add(.noCostlyTap, id, "\(input) sends \(command), \(here(path))")
        }
      case .call, .text, .openLink:
        // iPhone may have no way to.
        if tap(.failed(step), on: shown, after, path + [input], [], &walked) { out = true }
      case .chooseApps(let lock):
        if case .choseApps = input { break }
        if tap(.choseApps(lock, 3), on: shown, after, path + [input], [], &walked) { out = true }
      case .share, .fade, .listen, .stopListening: break
      }
    }
    if now.lock.isNight, input == .leftAlone, steps != [.fade] || after != state {
      walked.add(.doingNothing, id, "left alone, it does \(steps), \(here(path))")
    }
    if steps.isEmpty, after == state, mustDoSomething(input) {
      walked.add(.leadsSomewhere, id, "nothing happens on \(input), \(here(path))")
    }
    if after != state { visit(id, after, path + [input]) }
    return out
  }

  /// iPhone's contact list is the one question allowed at night, and only from a button that says it's
  /// about a person. Not on the way to another page, and not after another answer.
  private func isAskedFor(
    _ question: SystemQuestion, by input: PageInput, _ buttons: [PageButton], stayed: Bool
  ) -> Bool {
    guard question == .chooseContact, stayed, case .tap(let id) = input,
      let words = buttons.first(where: { $0.id == id })?.label.text.lowercased()
    else { return false }
    return words.contains("someone") || words.contains("contact")
  }

  private func mustDoSomething(_ input: PageInput) -> Bool {
    switch input {
    // Refused by iPhone, left alone, emptied, or a time at its limit: staying put is an answer.
    case .answered, .choseApps, .failed, .heard, .leftAlone, .type, .step: false
    case .tap, .toggle, .choose, .move, .time, .day: true
    }
  }
}

/// Taps everything on every page of one feature, at every moment, and says what's wrong. What a page
/// should say is for the feature's own tests: this finds what no page may do.
public struct Robot<F: Feature> {
  public let faults: Set<String>
  /// Pages of other features this one opens.
  public let opens: Set<PageID>
  /// How many pages and states were drawn.
  public let pages: Int

  public init(
    _ feature: F.Type, at moments: [Snapshot] = Moments.all, nights: [Snapshot] = Moments.nights
  ) {
    let named = moments.map { now in
      let time = now.calendar.dateComponents([.hour, .minute], from: now.now)
      return Pages.Moment("\(time.hour ?? 0):\(time.minute ?? 0), \(now.lock.state)", now)
    }
    var walked = sideBySide(feature, named)
    for night in Pages.numbered(nights) { walk(feature, night, &walked) }
    faults = Set(walked.faults.map(\.description))
    opens = walked.opens
    pages = walked.pages
  }
}
