import Foundation
import Promises
import StageRules

/// Taps everything on every page of a feature, at every moment, a few taps deep, and says what's
/// wrong. What a page should say is for the feature's own tests: this finds what no page may do.
public struct Robot<F: Feature> {
  private let moments: [Snapshot]
  private let depth: Int
  public private(set) var faults: Set<String> = []
  /// Pages of other features this one opens.
  public private(set) var opens: Set<PageID> = []
  /// Pages of this feature that were drawn after a tap or opened from outside.
  public private(set) var pages = 0
  private var seen: Set<String> = []

  /// Three taps reach most of a page's states. A long flow can ask for more.
  public init(_ feature: F.Type, at moments: [Snapshot] = Moments.all, depth: Int = 3) {
    self.moments = moments
    self.depth = depth
    for now in moments {
      seen = []
      for page in F.pages { visit(page, F.start(page, now), now, depth) }
    }
  }

  private mutating func visit(_ id: PageID, _ state: F.State, _ now: Snapshot, _ left: Int) {
    let page = F.page(id, state, now)
    // The state is part of it: two pages that look the same may answer differently.
    guard seen.insert("\(left) \(id.rawValue) \(state)").inserted else { return }
    pages += 1
    look(page, id, now)
    guard left > 0 else { return }
    for input in page.taps { tap(input, id, state, now, left) }
    // Left alone, a page may do nothing.
    tap(.leftAlone, id, state, now, left)
  }

  private mutating func look(_ page: Page, _ id: PageID, _ now: Snapshot) {
    if page.id != id { fault("draws \(page.id.rawValue) instead", id, now) }
    if !page.hasWayOut { fault("no way out", id, now) }
    if let main = page.main, main.kind != .main, main.kind != .delete {
      fault("the filled button isn't one: \(main.id)", id, now)
    }
    if page.others.contains(where: { $0.kind == .main }) { fault("two filled buttons", id, now) }
    if page.others.count > (page.light == .awakeAtNight ? 4 : 2) {
      fault("too many buttons", id, now)
    }
    let taps = page.taps.map { "\($0)" }
    if Set(taps).count < taps.count { fault("two things answer to one name", id, now) }
    if LightLevel.of(page, now).isNight {
      for found in HalfAsleep.faults(page, now) { fault("at night, \(found)", id, now) }
    }
  }

  private mutating func tap(
    _ input: PageInput, _ id: PageID, _ before: F.State, _ now: Snapshot, _ left: Int
  ) {
    var state = before
    let steps = F.tap(input, on: id, &state, now)
    if steps.isEmpty, state == before, input.shouldDoSomething {
      fault("nothing happens on \(input)", id, now)
    }
    var here: PageID? = id
    for step in steps {
      switch step {
      case .go(let page):
        if F.pages.contains(page) { here = page } else { opens.insert(page) }
      case .send(.open(let page)): opens.insert(page)
      case .back, .close: here = nil
      case .ask(let question):
        for answer in [true, false] {
          tap(.answered(question, answer), here ?? id, state, now, left - 1)
        }
      case .send, .call, .text, .openLink, .share, .fade: break
      }
    }
    if let here, left > 0 { visit(here, state, now, left - 1) }
  }

  private mutating func fault(_ what: String, _ id: PageID, _ now: Snapshot) {
    let time = now.calendar.dateComponents([.hour, .minute], from: now.now)
    // The first moment it happens is enough to find it.
    guard !faults.contains(where: { $0.hasPrefix("\(id.rawValue): \(what)") }) else { return }
    faults.insert(
      "\(id.rawValue): \(what) (\(time.hour ?? 0):\(time.minute ?? 0), \(now.lock.state))")
  }
}

extension PageInput {
  fileprivate var shouldDoSomething: Bool {
    switch self {
    // Refused by iPhone, left alone, or emptied: staying put is an answer.
    case .answered, .leftAlone, .type: false
    // A time at its limit stays there.
    case .step: false
    case .tap, .toggle, .choose, .move, .time, .day: true
    }
  }
}
