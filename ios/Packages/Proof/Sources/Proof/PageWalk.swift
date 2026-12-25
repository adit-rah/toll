import Foundation
import Promises
import StandIns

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

  /// Morning to small hours, the lock's other states, and the same night hour over 30 nights.
  public static var moments: [Moment] {
    var moments: [Moment] = []
    let people = [People.losesTrack, People.nightOwl, People.shiftWorker, People.insomnia]
    for person in people {
      let hours = [(7, 30), (12, 0), (18, 20), (22, 50), (23, 45), (2, 30), (6, 30)]
      for (hour, minute) in hours {
        moments.append(
          Moment("\(person.id) \(hour):\(minute)", .standIn(person, at: .init(hour, minute))))
      }
    }
    let soon = Snapshot.standIn(at: .init(2, 30)).now.addingTimeInterval(300)
    let states: [LockState] = [
      .notSetUp(.apps), .broken(.accessOff), .open, .skipped, .paused(.ill, until: nil), .away,
      .due,
      .overdue(since: soon), .waiting(opens: soon), .unlocked(.fiveMinutes, locksAgain: soon),
      .unlocked(.urgent, locksAgain: soon),
    ]
    for state in states {
      moments.append(Moment("2:30, \(state)", .standIn(at: .init(2, 30), state: state)))
    }
    let first = Night(year: 2026, month: 12, day: 1)
    for n in 0..<Numbers.nightsCompared {
      let night = first.adding(n, in: People.losesTrack.calendar)
      moments.append(
        Moment("same hour", night: n + 1, .standIn(at: .init(2, 30), night: night)))
    }
    return moments
  }

  /// Walks every feature from every page and state a tap can reach, at each moment.
  public static func check(_ features: [any Feature.Type], at moments: [Moment] = moments)
    -> [PageFault]
  {
    var faults: [PageFault] = []
    var seen: Set<String> = []
    func add(_ rule: PageRule, _ page: PageID, _ what: String) {
      guard seen.insert("\(rule.rawValue) \(page.rawValue)").inserted else { return }
      faults.append(PageFault(rule: rule, page: page, what: what))
    }
    var drawn: [PageID] = []
    for feature in features {
      for page in feature.pages {
        if drawn.contains(page) { add(.uniquePageIDs, page, "two features draw it") }
        drawn.append(page)
      }
    }
    let known = Set(drawn + [.tonight, .sleep, .friends, .settings])
    /// The order of controls on a night page, by page, state and the path that led there.
    var order: [String: [String]] = [:]
    for moment in moments {
      for feature in features {
        walk(feature, moment, known, &order, add)
      }
    }
    return faults
  }

  private static func walk<F: Feature>(
    _ feature: F.Type, _ moment: Moment, _ known: Set<PageID>, _ order: inout [String: [String]],
    _ add: (PageRule, PageID, String) -> Void
  ) {
    let now = moment.now
    var queue = F.pages.map { (page: $0, state: F.start($0, now), path: "") }
    var visited: [PageID: [F.State]] = [:]
    for item in queue { visited[item.page, default: []].append(item.state) }
    var leadsTo: [PageID: Set<PageID>] = [:]
    var canLeave: Set<PageID> = []

    func visit(_ page: PageID, _ state: F.State, _ path: String) {
      let states = visited[page, default: []]
      guard states.count < Numbers.statesKeptPerPage, !states.contains(state) else { return }
      visited[page, default: []].append(state)
      queue.append((page, state, path))
    }

    var next = 0
    while next < queue.count {
      let (id, state, path) = queue[next]
      next += 1
      let page = F.page(id, state, now)
      let here = "at \(moment.name)\(path)"
      if page.id != id { add(.uniquePageIDs, id, "draws itself as \(page.id.rawValue)") }
      for (rule, what) in look(page, now) { add(rule, id, "\(what), \(here)") }
      var out = page.wayOut != nil || page.tab != nil
      if out { canLeave.insert(id) }
      if moment.night > 0 {
        let key = "\(id.rawValue)\(path)"
        let ids = controls(of: page, now)
        if let before = order[key], before != ids {
          add(.nothingSwaps, id, "\(before) became \(ids) on another night")
        }
        order[key] = ids
      }

      var taps = inputs(of: page, now) + [.leftAlone]
      var tapped = 0
      while tapped < taps.count {
        let input = taps[tapped]
        tapped += 1
        var after = state
        let steps = F.tap(input, on: id, &after, now)
        let step = "\(path), \(input)"
        for effect in steps {
          switch effect {
          case .go(let target):
            if !known.contains(target) {
              add(.leadsSomewhere, id, "\(input) goes to \(target.rawValue), which nothing draws")
            } else if F.pages.contains(target) {
              leadsTo[id, default: []].insert(target)
              visit(target, after, step)
              if target != id, input != .leftAlone { out = true }
            } else {
              canLeave.insert(id)
              out = true
            }
          case .back, .close:
            canLeave.insert(id)
            out = true
          case .ask(let question):
            if now.lock.isNight { add(.nothingNew, id, "\(input) asks for \(question), \(here)") }
            if case .answered = input { break }
            taps += [.answered(question, true), .answered(question, false)]
          case .send(let command):
            if now.lock.isNight, isCostly(command) {
              add(.noCostlyTap, id, "\(input) sends \(command), \(here)")
            }
          case .call, .text, .openLink, .share, .fade: break
          }
        }
        if now.lock.isNight, input == .leftAlone, steps != [.fade] || after != state {
          add(.doingNothing, id, "left alone, it does \(steps), \(here)")
        }
        let button = ([page.corner, page.main].compactMap { $0 } + page.others).contains {
          input == .tap($0.id)
        }
        if button, steps.isEmpty, after == state {
          add(.leadsSomewhere, id, "\(input) does nothing, \(here)")
        }
        if after != state { visit(id, after, step) }
      }
      if !out { add(.wayOut, id, "no cross, no arrow, no tab, no button that leaves, \(here)") }
    }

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
      add(.noDeadEnd, page, "no chain of taps gets out, at \(moment.name)")
    }
  }
}
