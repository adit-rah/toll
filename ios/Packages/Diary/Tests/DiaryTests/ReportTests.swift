import Foundation
import Promises
import SavedFiles
import Testing

@testable import Diary

@Suite struct ReportTests {
  let clock = Clock()

  @Test func aReportReadsLikeThis() {
    let diary = clock.diary()
    diary.note(.started)
    clock.pass(3 * 3600)
    diary.note(.stage(.page(.tonight)))
    var now = snapshot(at: clock.now)
    now.allowed = [.screenTime: true, .notifications: false]
    now.usual = UsualHours(
      weeknights: .init(lock: TimeOfDay(23, 0), unlock: TimeOfDay(7, 5)),
      weekend: .init(lock: TimeOfDay(0, 30), unlock: TimeOfDay(9, 0)))
    now.usual?.byWeekday[1] = nil
    now.snag = Snag(
      app: "", iOS: "", phone: "",
      events: [.init(.notSaved, times: 2, last: nil, file: "day.json", error: "NSPOSIX 28")])
    let state = StateNow(
      app: "0.4.1 (57)", iOS: "26.5", up: ["plan", "lock"], off: [], standingIn: ["friends"],
      files: [
        FileLook("plan.json", .data(Data(#"{"value":1,"schema":3}"#.utf8)), false),
        FileLook("day.json", .nothing, false), FileLook("sunday.json", .nothing, false),
      ], snapshot: now)
    #expect(
      diary.report(state) == """
        WHAT HAPPENED
        Version 0.4.1 (57), iOS 26.5
        Taken 2026-03-04 03:20:00, clock +01:00
        Lock: open, 3 apps, 2026-03-04 04:20:00 to 2026-03-04 12:20:00
        Usual lock, from Sunday: none, 23:00-07:05, 23:00-07:05, 23:00-07:05, 23:00-07:05, 00:30-09:00, 00:30-09:00
        Allowed: notifications no, screenTime yes
        Parts in use: lock, plan
        Parts off: none
        Stand-ins: friends
        Fault: notSaved, day.json, NSPOSIX 28, 2 times
        Files:
        - plan.json: 22 bytes, version 3, readable
        Not there: day.json, sunday.json

        The last 2 steps:
        This run:
        2026-03-04
        00:20:00 app started
        03:20:00 page tonight
        """)
  }

  /// Being ill, and the names of daytime locks and friends, are in what the page is given.
  @Test func theLockSaysNothingOfWhy() {
    let paused = LockStatus(
      .paused(.ill, until: nil), span: nil, apps: 2, unlocksLeft: nil, version: 1,
      daytime: [DaytimeOn(id: UUID(), name: secret, until: clock.now)])
    let state = StateNow(
      app: "", iOS: "", up: [], off: [], standingIn: [], files: [],
      snapshot: snapshot(at: clock.now, paused))
    let report = clock.diary().report(state)
    #expect(report.contains("Lock: paused, 2 apps, no times\n"))
    #expect(!report.contains("ill") && !report.contains(secret))
  }
}
