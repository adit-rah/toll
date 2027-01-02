import Foundation
import Promises
import Testing

@testable import SetupPages

/// Someone who puts the phone down halfway and comes back tomorrow.
@Suite struct LeavingTests {
  @Test func everythingAnsweredIsThereTomorrow() async {
    let phone = await Phone()
    await phone.tap("begin")
    phone.go(7, 12)
    phone.reopen()
    #expect(phone.page == .keepsUp)
    await phone.choose("keeps", "cantStopThinking")
    await phone.choose("keeps", "troubleSleeping")
    phone.go(8, 12)
    phone.reopen()
    // Both ticks, and the page they were on.
    #expect(phone.page == .keepsUp)
    #expect(phone.ticked == ["cantStopThinking", "troubleSleeping"])
    await phone.choose("keeps", "troubleSleeping")
    await phone.tap("answered")
    #expect(phone.page == .askTimes)
    phone.go(8, 13)
    phone.reopen()
    #expect(phone.page == .askTimes)
    await phone.tap("type")
    #expect(phone.page == .typeTimes)
    await phone.put(.step("asleep", 2))
    await phone.tap("use")
    #expect(phone.page == .intoBed)
    #expect(phone.drawn.says.contains("11:10 pm"))
    await phone.tap("bed-set")
    #expect(phone.page == .whichApps)
    phone.go(9, 12)
    phone.reopen()
    #expect(phone.page == .whichApps)
    await phone.tap("choose")
    phone.go(9, 13)
    phone.reopen()
    #expect(phone.page == .offers)
    await phone.pastOffers()
    phone.go(10, 12)
    phone.reopen()
    #expect(phone.page == .firstPlan && phone.drawn.says.contains("10:40 pm to 7:00 am"))
    #expect(Setup.unfinished(phone.snapshot) == Setup.landings)
    #expect(Setup.landings.count == 6)
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(22, 40) && !phone.snapshot.lock.isPaused)
    phone.reopen()
    #expect(phone.page == .tonight)
  }

  @Test func aLineSwitchedOffStaysOff() async {
    let phone = await StartTests.atThePlan(typed: true, 19)
    await phone.put(.toggle("dimLights", false))
    phone.reopen()
    let row = phone.rows.first { $0.id == "dimLights" }
    #expect(row?.end == .toggle(false))
    await phone.put(.toggle("dimLights", true))
    #expect(phone.rows.first { $0.id == "dimLights" }?.time?.text == "10:40\u{a0}pm")
  }

  @Test func whatAnotherVersionWroteIsReadAsFarAsItGoes() throws {
    let odd = Data(#"{"page":"setup-apps","keepsUp":["losesTrack"],"bed":"late","new":1}"#.utf8)
    let kept = try JSONDecoder().decode(SetupKept.self, from: odd)
    #expect(kept.page == .whichApps && kept.keepsUp == [.losesTrack] && kept.bed == nil)
    #expect(!kept.finished)
    // As the first version writes it.
    let first = Data(
      #"""
      {"answered":true,"bed":{"minutes":1350},"finished":true,"justTheLock":true,
      "keepsUp":["scheduleChanges"],"locks":{"byWeekday":{"2":{"byHand":false,
      "lock":{"minutes":1380},"unlock":{"minutes":420}}}},"page":"setup-plan","sawApps":true,
      "sentLocks":true,"sentWeekend":true,"sleepsInDay":true,
      "week":{"asleep":{"minutes":1410},"awake":{"minutes":420}},
      "weekend":{"asleep":{"minutes":30},"awake":{"minutes":540}}}
      """#.utf8)
    let old = try JSONDecoder().decode(SetupKept.self, from: first)
    #expect(old.bed == TimeOfDay(22, 30) && old.finished && old.justTheLock && old.answered)
    #expect(old.keepsUp == [.scheduleChanges] && old.page == .firstPlan && old.sawApps)
    #expect(old.locks?.byWeekday[2]?.lock == TimeOfDay(23) && old.sentLocks && old.sleepsInDay)
    #expect(old.week?.asleep == TimeOfDay(23, 30) && old.weekend?.awake == TimeOfDay(9))
    let all = SetupKept()
    #expect(try JSONDecoder().decode(SetupKept.self, from: JSONEncoder().encode(all)) == all)
  }

  @Test func anotherPartsCommandIsLeftAlone() throws {
    var own = OwnState()
    #expect(!own.keepSetup(try OwnCommand("help", SetupKept())))
    #expect(own == OwnState())
  }
}

extension Phone {
  var ticked: Set<String> {
    for case .choices(_, _, let chosen, _) in drawn.parts { return chosen }
    return []
  }
}
