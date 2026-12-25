import Foundation
import Testing

@testable import PhoneTest

struct RealLockTests {
  let start = Date(timeIntervalSince1970: 1_800_000_000)

  func entry(_ kind: String, _ fields: [String: String] = [:], after: Double = 0) -> Entry {
    Entry(at: start.addingTimeInterval(after), kind: kind, fields: fields)
  }

  func tries(_ count: Int, waiting: Bool) -> [Entry] {
    (0..<count).map {
      entry("urgent.try", ["before": waiting && $0 == 0 ? "waiting" : "locked", "opened": "1"])
    }
  }

  @Test func urgentNeedsTenTriesOneOfThemDuringTheWait() {
    #expect(Judge.verdict(.urgent, tries(10, waiting: true)).result == .pass)
    #expect(Judge.verdict(.urgent, tries(9, waiting: true)).result == .cantTell)
    #expect(Judge.verdict(.urgent, tries(10, waiting: false)).result == .cantTell)
    let blocked = tries(10, waiting: true) + [entry("urgent.blocked")]
    #expect(Judge.verdict(.urgent, blocked).result == .fail)
    let shut = [entry("urgent.try", ["opened": "0"])]
    #expect(Judge.verdict(.urgent, shut).result == .fail)
  }

  func night(_ day: Int, start word: String = "onTime", end: String = "onTime") -> Entry {
    let lock = start.addingTimeInterval(Double(day) * 86_400)
    return entry(
      "ontime.night",
      [
        "night": "\(day)", "start": word, "end": end, "lockAt": Entry.stamp(lock),
        "unlockAt": Entry.stamp(lock.addingTimeInterval(30_000)),
      ])
  }

  var confirmed: [Entry] {
    ["blocked", "opened"].map { entry("ontime.answer", ["asked": $0, "yes": "1"]) }
  }

  @Test func threeClosedNightsPass() {
    let nights = [entry("ontime.begin")] + (1...3).map { night($0) } + confirmed
    #expect(Judge.verdict(.ontime, nights).result == .pass)
    let unconfirmed = [entry("ontime.begin")] + (1...3).map { night($0) }
    #expect(Judge.verdict(.ontime, unconfirmed).result == .cantTell)
  }

  @Test func aNightWithTheAppOpenAtItsLockTimeDoesntCount() {
    let nights = [entry("ontime.begin")] + (1...3).map { night($0) } + confirmed
    let opened = entry("app.opened", after: 86_400 + 300)
    #expect(Judge.verdict(.ontime, nights + [opened]).result == .cantTell)
  }

  @Test func oneLateNightFails() {
    for bad in [night(4, start: "late"), night(4, start: "never"), night(4, end: "late")] {
      let nights = [entry("ontime.begin")] + (1...3).map { night($0) } + confirmed + [bad]
      #expect(Judge.verdict(.ontime, nights).result == .fail)
    }
  }

  @Test func erasingNeedsAnOpenAppAndAQuietNight() {
    func said(_ asked: String, _ yes: String) -> Entry {
      entry("erase.answer", ["asked": asked, "yes": yes], after: 10)
    }
    let done = [entry("erase.done", ["clean": "1"])]
    #expect(Judge.verdict(.erase, done).result == .cantTell)
    let good = done + [said("opened", "1"), said("lockedLater", "0")]
    #expect(Judge.verdict(.erase, good).result == .pass)
    #expect(Judge.verdict(.erase, done + [said("opened", "0")]).result == .fail)
    #expect(Judge.verdict(.erase, done + [said("lockedLater", "1")]).result == .fail)
    #expect(Judge.verdict(.erase, [entry("erase.done", ["clean": "0"])]).result == .fail)
  }

  @Test func onlyLockNowCountsAsAWidgetTap() {
    let undo = entry("widget.tap", ["asked": "undo", "locked": "0"])
    let slow = (0..<4).map { _ in
      entry("widget.tap", ["asked": "lockNow", "locked": "1", "ms": "2500"])
    }
    #expect(Judge.verdict(.widget, [undo, undo, undo, undo]).result == .cantTell)
    #expect(Judge.verdict(.widget, slow).result == .fail)
  }

  @Test func theOldLockHasToArriveWithItsTimesAppsAndDaytimeOff() {
    func looked(_ setUp: String, on: String) -> Entry {
      entry("carried.seen", ["setUp": setUp, "apps": "4", "daytime": "1", "daytimeOn": on])
    }
    func said(_ asked: String, _ yes: String) -> Entry {
      entry("carried.answer", ["asked": asked, "yes": yes])
    }
    let same = [said("times", "1"), said("apps", "1")]
    #expect(Judge.verdict(.carried, [looked("1", on: "0")] + same).result == .pass)
    #expect(Judge.verdict(.carried, [looked("1", on: "0")]).result == .cantTell)
    #expect(Judge.verdict(.carried, [looked("1", on: "1")] + same).result == .fail)
    #expect(Judge.verdict(.carried, [looked("0", on: "0")] + same).result == .fail)
    let changed = [looked("1", on: "0"), said("times", "1"), said("apps", "0")]
    #expect(Judge.verdict(.carried, changed).result == .fail)
  }

  @Test func aLinkThatDoesntGoThroughWhileShutFailsAndShortNumbersAreRefused() {
    func said(_ asked: String, _ yes: Bool) -> Entry {
      entry("reach.answer", ["asked": asked, "yes": yes ? "1" : "0"])
    }
    let looked = Reach.ways.flatMap { way in
      Reach.apps.map { said(Reach.key(way.key, $0), true) }
    }
    #expect(Judge.verdict(.reach, looked).result == .cantTell)
    let through = looked + [said("call", true), said("text", true)]
    #expect(Judge.verdict(.reach, through).result == .pass)
    #expect(Judge.verdict(.reach, looked + [said("call", false)]).result == .fail)
    let nothingShut = Reach.ways.flatMap { way in
      Reach.apps.map { said(Reach.key(way.key, $0), false) }
    }
    #expect(Judge.verdict(.reach, nothingShut).result == .pass)
    #expect(Reach.ownNumber("911") == nil)
    #expect(Reach.ownNumber("9-8-8") == nil)
    #expect(Reach.ownNumber("112") == nil)
    #expect(Reach.ownNumber("+1 (555) 010-0100") == "+15550100100")
  }
}
