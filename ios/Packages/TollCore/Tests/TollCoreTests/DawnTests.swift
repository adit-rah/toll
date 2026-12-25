import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D123: when Start dawn shows and Start is allowed, the light at any instant, the stop rules and
/// the night's record.
struct DawnTests {
  /// Set up and bought, Dawn on, the night 10:30 pm – 7:00 am locked 30 min before and 15 after.
  func state(on: Bool = true, purchased: Bool = true) -> DuskState {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 16, 21)
    state.trial.start = date(2026, 11, 16, 21)
    state.trial.purchased = purchased
    state.gap = .growing(from: 30, to: 60)
    state.after = .growing(from: 15, to: 30)
    state.dawn.on = on
    return state
  }

  func offer(_ state: DuskState, _ now: Date, oled: Bool = true, running: Bool = false)
    -> DawnNight?
  {
    DawnRules.offer(state, now: now, calendar: london, oled: oled, running: running)
  }

  // MARK: When Start dawn shows

  @Test func showsFromTheLockUntilTheNightEndsAtWake() throws {
    #expect(offer(state(), date(2026, 11, 17, 21, 59)) == nil)
    let gap = try #require(offer(state(), date(2026, 11, 17, 22, 15)))
    #expect(gap.lock == date(2026, 11, 17, 22))
    #expect(gap.end == date(2026, 11, 18, 7))
    #expect(gap.dawn == date(2026, 11, 18, 6, 30))
    #expect(gap.lockEnd == date(2026, 11, 18, 7, 15))
    #expect(gap.night == date(2026, 11, 17, 0))
    #expect(offer(state(), date(2026, 11, 18, 6, 50)) == gap)
    // The buffer after waking is still locked, but the night has ended.
    #expect(offer(state(), date(2026, 11, 18, 7, 5)) == nil)
  }

  @Test func needsDawnOnEntitledAnOLEDPhoneAndNoDawnOnScreen() {
    let night = date(2026, 11, 17, 23, 40)
    #expect(offer(state(), night) != nil)
    #expect(offer(state(on: false), night) == nil)
    #expect(offer(state(), night, oled: false) == nil)
    #expect(offer(state(), night, running: true) == nil)
    var off = state(purchased: false)
    off.trial.entitled = false
    #expect(offer(off, night) == nil)
    var switchedOff = state()
    switchedOff.blocks[0].isOn = false
    #expect(offer(switchedOff, night) == nil)
  }

  @Test func awayFromHomeStillOffersIt() {
    var away = state()
    away.presence[homePlace.id] = Presence(isInside: false, at: date(2026, 11, 17, 20))
    #expect(offer(away, date(2026, 11, 17, 23, 40)) != nil)
  }

  @Test func startNeedsAChargerOrFortyPercent() {
    #expect(DawnRules.canStart(DawnPower(level: 0.05, charging: true)))
    #expect(DawnRules.canStart(DawnPower(level: 0.40, charging: false)))
    #expect(!DawnRules.canStart(DawnPower(level: 0.39, charging: false)))
    // The simulator can't say.
    #expect(DawnRules.canStart(DawnPower(level: nil, charging: false)))
  }

  @Test func theSheetSaysWhenAndThePower() throws {
    let night = try #require(offer(state(), date(2026, 11, 17, 23)))
    let charging = DawnSheet(
      night: night, power: DawnPower(level: 0.5, charging: true), now: date(2026, 11, 17, 23),
      calendar: london)
    #expect(plain(charging.title) == "Dawn at 6:30 am")
    #expect(plain(charging.detail) == "Dark until then, full light by 7:00 am.")
    #expect(charging.powerLine == "Charging")
    let unplugged = DawnSheet(
      night: night, power: DawnPower(level: 0.64, charging: false), now: date(2026, 11, 17, 23),
      calendar: london)
    #expect(unplugged.powerLine == "Not charging · 64%")
    #expect(unplugged.canStart)
    let low = DawnSheet(
      night: night, power: DawnPower(level: 0.32, charging: false), now: date(2026, 11, 17, 23),
      calendar: london)
    #expect(low.power == .low(percent: 32))
    #expect(low.powerLine == "Plug in to start · 32%")
    #expect(!low.canStart)
    let late = DawnSheet(
      night: night, power: DawnPower(level: 1, charging: true), now: date(2026, 11, 18, 6, 40),
      calendar: london)
    #expect(plain(late.title) == "Dawn started at 6:30 am")
  }

  // MARK: The light

  @Test func darkUntilTheRiseThenRedAmberWarmWhiteThenFullLightThenOver() {
    let end = date(2026, 11, 18, 7)
    #expect(DawnLight.at(date(2026, 11, 18, 6, 29), end: end) == .dark)
    let ten = DawnLight.at(date(2026, 11, 18, 6, 40), end: end)
    #expect(ten.phase == .rising)
    #expect(abs(ten.glow - 1.0 / 3) < 0.0001)
    // Still mostly deep red, at a ninth of full brightness, the screen's top barely touched.
    #expect(ten.warmth < 0.25)
    #expect(abs(ten.brightness - 1.0 / 9) < 0.0001)
    #expect(ten.wash < 0.05)
    let twenty = DawnLight.at(date(2026, 11, 18, 6, 50), end: end)
    #expect(twenty.glow > ten.glow)
    #expect(twenty.brightness > ten.brightness)
    #expect(twenty.wash > ten.wash)
    // Amber by two thirds of the way.
    #expect(twenty.warmth > 0.5 && twenty.warmth < 0.6)
    #expect(
      DawnLight.at(end, end: end)
        == DawnLight(phase: .morning, progress: 1, wash: 1, warmth: 1, brightness: 1))
    #expect(DawnLight.at(date(2026, 11, 18, 7, 29), end: end).phase == .morning)
    #expect(DawnLight.at(date(2026, 11, 18, 7, 30), end: end).phase == .over)
  }

  /// Worked out from the clock alone: started late, it's where the rise already is.
  @Test func startingLatePicksUpMidRise() {
    let end = date(2026, 11, 18, 7)
    let fromDark = (0...45).map { DawnLight.at(date(2026, 11, 18, 6, 10 + $0), end: end) }
    #expect(fromDark[35] == DawnLight.at(date(2026, 11, 18, 6, 45), end: end))
    // Never reverses.
    let brightness = fromDark.map(\.brightness)
    #expect(brightness == brightness.sorted())
  }

  @Test func seriousHeatHoldsTheBrightness() {
    let light = DawnLight.rising(0.8)
    #expect(light.held(under: 0.3).brightness == 0.3)
    #expect(light.held(under: nil) == light)
    #expect(DawnLight.rising(0.1).held(under: 0.3).brightness < 0.3)
  }

  @Test func seeItIsTheSameRiseInFifteenSeconds() {
    #expect(DawnLight.preview(1) == .dark)
    #expect(DawnLight.preview(7).phase == .rising)
    #expect(DawnLight.preview(13).phase == .morning)
    #expect(DawnLight.preview(15).phase == .over)
    let brightness = stride(from: 0.0, through: 15, by: 0.5).map {
      DawnLight.preview($0).brightness
    }
    #expect(brightness == brightness.sorted())
  }

  // MARK: Stopping

  @Test func stopsAtCriticalHeatOrTwentyPercentUnplugged() {
    let full = DawnPower(level: 1, charging: false)
    #expect(DawnRules.check(full, heat: .nominal) == .go)
    #expect(DawnRules.check(full, heat: .fair) == .go)
    #expect(DawnRules.check(full, heat: .serious) == .hold)
    #expect(DawnRules.check(full, heat: .critical) == .stop(.heat))
    #expect(
      DawnRules.check(DawnPower(level: 0.2, charging: false), heat: .nominal) == .stop(.battery))
    #expect(DawnRules.check(DawnPower(level: 0.21, charging: false), heat: .nominal) == .go)
    #expect(DawnRules.check(DawnPower(level: 0.05, charging: true), heat: .nominal) == .go)
    #expect(DawnRules.check(DawnPower(level: nil, charging: false), heat: .nominal) == .go)
    #expect(
      DawnRules.check(DawnPower(level: 0.1, charging: false), heat: .serious) == .stop(.battery))
  }

  // MARK: The night's record

  @Test func startRecordsTheNightAndTheFirstStopWins() throws {
    var s = state()
    #expect(apply(.dawn(.start), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.dawn.run == DawnRun(night: date(2026, 11, 17, 0), started: date(2026, 11, 17, 23)))
    apply(.dawn(.stop(.closed)), &s, date(2026, 11, 18, 2, 14))
    apply(.dawn(.stop(.battery)), &s, date(2026, 11, 18, 3))
    let run = try #require(s.dawn.run)
    #expect(run.stop == .closed)
    #expect(run.stoppedAt == date(2026, 11, 18, 2, 14))
    // The next night replaces it.
    apply(.dawn(.start), &s, date(2026, 11, 18, 23))
    #expect(s.dawn.run?.isOpen == true)
    #expect(s.dawn.run?.night == date(2026, 11, 18, 0))
  }

  @Test func startOutsideTheNightRecordsNothing() {
    var s = state()
    apply(.dawn(.start), &s, date(2026, 11, 17, 15))
    #expect(s.dawn.run == nil)
    apply(.dawn(.stop(.closed)), &s, date(2026, 11, 17, 15))
    #expect(s.dawn.run == nil)
  }

  @Test func offTakesTheReminderWithIt() {
    var s = state(on: false)
    apply(.dawn(.reminder(true)), &s, date(2026, 11, 17, 15))
    #expect(!s.dawn.reminder)
    apply(.dawn(.on(true)), &s, date(2026, 11, 17, 15))
    apply(.dawn(.reminder(true)), &s, date(2026, 11, 17, 15))
    #expect(s.dawn.reminder)
    apply(.dawn(.on(false)), &s, date(2026, 11, 17, 15))
    #expect(!s.dawn.on && !s.dawn.reminder)
  }

  @Test func lastNightsCardSaysWhyThereWasNoDawn() {
    let night = date(2026, 11, 17, 0)
    func run(_ stop: DawnRun.Stop) -> DawnRun {
      DawnRun(
        night: night, started: date(2026, 11, 17, 23), stop: stop,
        stoppedAt: date(2026, 11, 18, 2, 14))
    }
    let line = { (stop: DawnRun.Stop) in
      plain(DawnRules.stoppedLine(run(stop), night: night, calendar: london))
    }
    #expect(line(.closed) == "Dawn stopped at 2:14 am: Dusk was closed")
    #expect(line(.battery) == "Dawn stopped at 2:14 am: the battery was at 20%")
    #expect(line(.heat) == "Dawn stopped at 2:14 am: the phone was too hot")
    #expect(line(.left) == nil)
    #expect(line(.ended) == nil)
    #expect(
      DawnRules.stoppedLine(run(.closed), night: date(2026, 11, 16, 0), calendar: london) == nil)
  }

  @Test func theStateFileKeepsDawnAndOlderBuildsDontWriteOverIt() throws {
    var s = state()
    #expect(s.reader == 6)
    s.dawn = Dawn()
    #expect(s.reader == DuskState.minReader)
    let old = #"{"schema":5,"minReader":4,"blocks":[]}"#
    let reading = DuskStore.reading(Data(old.utf8))
    #expect(reading.state.dawn == Dawn())
    #expect(reading.state.schema == DuskState.schema)
    let unknown =
      #"{"schema":6,"minReader":6,"dawn":{"on":true,"run":{"night":"2026-11-17T00:00:00Z","started":"2026-11-17T23:00:00Z","stop":"melted"}}}"#
    let read = DuskStore.decode(Data(unknown.utf8))
    #expect(read.dawn.on)
    #expect(read.dawn.run?.stop == .ended)
  }

  @Test func lcdPhonesAreIOS26sThree() {
    #expect(TollConfig.defaults.dawn.lcdModels == ["iPhone12,1", "iPhone12,8", "iPhone14,6"])
  }

  func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }
}
