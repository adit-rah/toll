import Foundation
import PhoneTest
import Testing

private func entry(_ kind: String, _ fields: [String: String] = [:], at seconds: Int = 0) -> Entry {
  Entry(
    at: Date(timeIntervalSince1970: TimeInterval(1_800_000_000 + seconds)), kind: kind,
    fields: fields)
}

private func times(_ count: Int, _ make: (Int) -> Entry) -> [Entry] { (0..<count).map(make) }

@Suite struct EntryTests {
  @Test func aLineReadsBack() {
    let one = entry("alarms.stopped", ["alarm": "a1", "after": "4"])
    #expect(Entry(line: one.line) == one)
  }

  @Test func aTornLineIsSkipped() {
    let good = entry("note.sent")
    #expect(Entry.all(in: "phone-test 1\ngarbage\n\(good.line)\n2026-") == [good])
  }

  @Test func aValueCannotAddWordsOrPairs() {
    let line = entry("x.y", ["k": "My Phone a=b"]).line
    #expect(line.hasSuffix("x.y k=My-Phone-a-b"))
  }

  @Test func anErrorKeepsItsWords() {
    let one = entry("setup.push", ["answer": "no", "text": "no valid \"aps\" entitlement = none"])
    #expect(Entry(line: one.line) == one)
  }

  @Test func timesAreUTC() {
    #expect(entry("x.y").line.hasPrefix("2027-01-15T08:00:00Z"))
  }
}

@Suite struct JudgeTests {
  @Test(arguments: Question.allCases) func nothingRunIsCantTell(_ question: Question) {
    #expect(Judge.verdict(question, []).result == .cantTell)
  }

  @Test func setupFailsOnAnyNoAndKeepsTheNewestAnswer() {
    let yes = entry("setup.push", ["answer": "yes"], at: 1)
    let no = entry("setup.push", ["answer": "no", "text": "refused"])
    #expect(Judge.verdict(.setup, [no]).result == .fail)
    #expect(Judge.verdict(.setup, [no]).seen == "push: no (refused)")
    #expect(Judge.verdict(.setup, [no, yes]).result == .pass)
    let unsure = entry("setup.health", ["answer": "can't-tell"])
    #expect(Judge.verdict(.setup, [yes, unsure]).result == .cantTell)
  }

  private func stopped(_ count: Int, after: Int = 3) -> [Entry] {
    times(count) { entry("alarms.stopped", ["alarm": "a\($0)", "after": "\(after)"]) }
  }

  @Test func twentyAlarmsPass() {
    #expect(Judge.verdict(.alarms, stopped(20)).result == .pass)
    #expect(Judge.verdict(.alarms, stopped(19)).result == .cantTell)
  }

  @Test func tappedAlarmsAreNotCountedTwice() {
    let tapped = times(20) { _ in entry("alarms.rangOnTime") }
    #expect(Judge.verdict(.alarms, tapped).result == .pass)
    #expect(Judge.verdict(.alarms, stopped(12) + tapped.prefix(12)).result == .cantTell)
  }

  @Test func aSlowStopDoesNotCountAndOneLateAlarmFails() {
    #expect(Judge.verdict(.alarms, stopped(20, after: 61)).result == .cantTell)
    #expect(Judge.verdict(.alarms, stopped(20) + [entry("alarms.rangLate")]).result == .fail)
    #expect(Judge.verdict(.alarms, [entry("alarms.didNotRing")]).result == .fail)
  }

  private func taps(_ count: Int) -> [Entry] {
    times(count) {
      // The second tap is the first after a restart.
      let uptime = $0 == 0 ? 90_000 : 40 + $0
      return entry("widget.tap", ["locked": "1", "closed": "1", "uptime": "\(uptime)"])
    }
  }

  @Test func widgetTaps() {
    let misses = times(3) { _ in entry("widget.nothing") }
    #expect(Judge.verdict(.widget, taps(147) + misses).result == .pass)
    #expect(Judge.verdict(.widget, taps(146) + misses).result == .cantTell)
    #expect(Judge.verdict(.widget, taps(10) + misses + [entry("widget.slow")]).result == .fail)
  }

  @Test func fiveMinutesNeedsFiveAndARestart() {
    let five = times(5) { entry("five.locked", ["late": "2", "restarted": $0 == 0 ? "1" : "0"]) }
    #expect(Judge.verdict(.five, five).result == .pass)
    #expect(Judge.verdict(.five, Array(five.dropFirst()) + [five[1]]).result == .cantTell)
    #expect(Judge.verdict(.five, five + [entry("five.missed")]).result == .fail)
    #expect(Judge.verdict(.five, [entry("five.locked", ["late": "121"])]).result == .fail)
  }

  @Test func updateDuringALock() {
    let during = entry("update.opened", ["running": "1", "updated": "1", "locked": "1"])
    let unlocked = entry("update.unlocked", ["late": "1"])
    #expect(Judge.verdict(.update, [during, unlocked]).result == .pass)
    #expect(Judge.verdict(.update, [during]).result == .cantTell)
    #expect(Judge.verdict(.update, [unlocked]).result == .cantTell)
    let dropped = entry("update.opened", ["running": "1", "updated": "1", "locked": "0"])
    #expect(Judge.verdict(.update, [dropped]).result == .fail)
    let stuck = entry("update.opened", ["running": "0", "locked": "1", "over": "300"])
    #expect(Judge.verdict(.update, [during, stuck]).result == .fail)
  }

  private func tap(_ label: String, boot: String, handed: String = "app") -> Entry {
    entry("app.tap", ["label": label, "handed": handed, "build": "1", "boot": boot])
  }

  @Test func whichApp() {
    let both = ["A", "B", "C"].flatMap { [tap($0, boot: "1"), tap($0, boot: "2")] }
    #expect(Judge.verdict(.app, both).result == .pass)
    #expect(Judge.verdict(.app, [tap("A", boot: "1")]).result == .cantTell)
    #expect(Judge.verdict(.app, both + [tap("D", boot: "2")]).result == .fail)
    #expect(Judge.verdict(.app, [tap("A", boot: "1", handed: "group")]).result == .fail)
  }

  @Test func walksNeedBothEndsAndTheAppClosed() {
    let walks = times(20) {
      entry($0 % 2 == 0 ? "place.left" : "place.came", ["closed": "1"], at: $0 * 60)
    }
    #expect(Judge.verdict(.place, walks).result == .pass)
    #expect(Judge.verdict(.place, Array(walks.prefix(10))).result == .cantTell)
    let gaps = [0, 2, 4].map { walks[$0] }
    #expect(Judge.verdict(.place, gaps).result == .fail)
  }

  @Test func theRestByTheirOwnLimits() {
    let locked = entry("health.whileLocked", ["read": "refused"])
    let after = entry("health.unlocked", ["read": "ok"])
    #expect(Judge.verdict(.health, [locked, after]).result == .pass)
    #expect(Judge.verdict(.health, [entry("health.unlocked", ["read": "error-5"])]).result == .fail)
    #expect(Judge.verdict(.link, [entry("link.opened", ["after": "0"])]).result == .fail)
    #expect(Judge.verdict(.note, [entry("note.answer", ["lit": "1"])]).result == .fail)
    #expect(Judge.verdict(.refresh, [entry("refresh.drawn", ["after": "301"])]).result == .fail)
    #expect(Judge.verdict(.memory, [entry("memory.woke")]).result == .fail)
    #expect(Judge.verdict(.calls, [entry("calls.phone", ["rang": "0"])]).result == .fail)
    #expect(
      Judge.verdict(.delete, [entry("delete.answer", ["how": "delete", "opened": "1"])]).result
        == .cantTell)
    #expect(Judge.verdict(.daylight, [entry("daylight.arrived", ["minutes": "9"])]).result == .pass)
  }

  @Test func theTableHasARowForEveryQuestionAndThePhone() {
    let text = Report.file([entry("phone", ["model": "iPhone16,1", "ios": "26.5", "build": "1"])])
    let table = Report.table(text)
    #expect(table.hasPrefix("Phone: iPhone16,1, iOS 26.5, build 1"))
    #expect(table.components(separatedBy: "| can't tell |").count == Question.allCases.count + 1)
  }
}
