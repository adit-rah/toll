import AllPages
import EarlyStartsPages
import Foundation
import FriendsPages
import Messages
import Pages
import Promises
import Proof
import SetupPages
import StandIns
import Synchronization

/// Every page of the app, walked from the ways into it. Proof's robot does the tapping.
enum House {
  /// The pages the four tabs show.
  static let tabs = Set(Page.Tab.allCases.map { PageID($0.rawValue) })

  /// What opens without a tap inside the app: a first launch, a tap on the widget or a notification,
  /// a page a part says is due, help from the reading screen, and the screen for an app that didn't
  /// open. A new way in goes here.
  static let outside: Set<PageID> = Set(
    MessagePage.allCases.map(\.id) + [
      PageID("cant-sleep"), PageID("help"), AllPages.barePage, PageID("new-zone"),
      EarlyStarts.pages[0], PageID("health-signs"),
      PageID("pick-up"),
      // An invitation's link.
      PageID("joining"),
    ])

  static func entrances(at moments: [Snapshot]) -> Set<PageID> {
    tabs.union(outside).union(moments.flatMap(Setup.unfinished))
      .union(moments.compactMap(FriendPages.afterLock))
  }

  static let drawn = Set(AllPages.features.flatMap { $0.pages })

  struct Walk {
    var reached: Set<PageID> = []
    var sent: [AppCommand] = []
  }

  /// Every page any chain of taps leads to from these, at any of the moments.
  static func walk(
    from entrances: Set<PageID>, at moments: [(now: Snapshot, states: Int)],
    until enough: (AppCommand) -> Bool = { _ in false }
  ) -> Walk {
    var found = Walk(reached: entrances)
    var next = entrances
    // What has been drawn at each moment, from a sibling page or an earlier round.
    var shown = Array(repeating: Set<PageID>(), count: moments.count)
    while !next.isEmpty, !found.sent.contains(where: enough) {
      let jobs = AllPages.features.compactMap { feature -> (any Feature.Type, [PageID])? in
        let pages = feature.pages.filter(next.contains)
        return pages.isEmpty ? nil : (feature, pages)
      }
      let results = Mutex<[Int: Doors]>([:])
      let before = shown
      DispatchQueue.concurrentPerform(iterations: jobs.count * moments.count) { index in
        let (feature, pages) = jobs[index / moments.count]
        let moment = index % moments.count
        let new = pages.filter { !before[moment].contains($0) }
        guard !new.isEmpty else { return }
        let doors = House.doors(feature, new, moments[moment])
        results.withLock { $0[index] = doors }
      }
      var asked: Set<PageID> = []
      for (index, doors) in results.withLock({ $0 }).sorted(by: { $0.key < $1.key }) {
        asked.formUnion(doors.asked)
        shown[index % moments.count].formUnion(doors.shown)
        found.sent += doors.sent
      }
      next = asked.subtracting(found.reached)
      found.reached.formUnion(next)
    }
    return found
  }

  static func doors<F: Feature>(
    _ feature: F.Type, _ pages: [PageID], _ moment: (now: Snapshot, states: Int)
  ) -> Doors {
    Doors(feature, from: pages, at: moment.now, statesKept: moment.states)
  }
}
