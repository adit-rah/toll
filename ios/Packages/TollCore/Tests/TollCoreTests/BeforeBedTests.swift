import Foundation
import SleepModel
import Testing

@testable import Lock
@testable import TollCore

/// D80: Before bed's helpers. The capsule and its one card only in the gap between the lock and
/// bed; Settings' switch and the breath's length; the breath's shape; the private `helper` in the
/// night record; and nothing counted anywhere.
struct BeforeBedTests {
  /// Set up on Monday the 16th, home set and at home, bought, the heads-up answered: a new install,
  /// so apps lock at 10:15 pm, 15 minutes before bed at 10:30.
  func installed(home: Bool = true) -> DuskState {
    var state = setUp()
    if !home { state.blocks = [sleepBlock(place: nil)] }
    #expect(
      apply(
        .finishSetup(
          sleep: sleepBlock(place: home ? homePlace.id : nil), home: home ? homePlace : nil,
          trialStart: date(2026, 11, 16, 15), fit: d76), &state, date(2026, 11, 16, 15)) == nil)
    state.trial.purchased = true
    state.dismissedCards = [TonightCard.headsUp.rawValue]
    run(&state, date(2026, 11, 16, 15))
    return state
  }

  /// Tuesday's lock has started: 10:20 pm, ten minutes before bed.
  func inTheGap(_ state: DuskState = BeforeBedTests().installed()) -> DuskState {
    var state = state
    run(&state, date(2026, 11, 17, 22, 15), .windowStart)
    return state
  }

  // MARK: Tonight

  @Test func oneCardIntroducesItOnceWithTheMinutesLeft() {
    var state = inTheGap()
    let now = date(2026, 11, 17, 22, 20)
    #expect(Copy.Helpers.card(minutes: 1) == "Something for the next minute?")
    #expect(apply(.dismissCard(.beforeBed), &state, now) == nil)
  }

  // MARK: Settings

  @Test func onByDefaultAndTheBreathStaysInItsRange() {
    var state = installed()
    #expect(state.helpers.on)
    #expect(state.helpers.breath(.defaults) == 3)
    #expect(
      apply(.helpers(Helpers(on: true, breathMinutes: 25)), &state, date(2026, 11, 17, 12)) == nil)
    #expect(state.helpers.breathMinutes == 10)
    #expect(
      apply(.helpers(Helpers(on: false, breathMinutes: 0)), &state, date(2026, 11, 17, 12)) == nil)
    #expect(state.helpers == Helpers(on: false, breathMinutes: 1))
  }

  @Test func aFileFromBeforeHasThemOn() throws {
    var state = installed()
    state.helpers = Helpers(on: false, breathMinutes: 5)
    let data = try DuskStore.encoder.encode(state)
    #expect(try DuskStore.decoder.decode(DuskState.self, from: data).helpers == state.helpers)
    var json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    json["helpers"] = nil
    let old = try JSONSerialization.data(withJSONObject: json)
    #expect(try DuskStore.decoder.decode(DuskState.self, from: old).helpers == Helpers())
  }

  // MARK: The breath

  @Test func aboutSixBreathsAMinuteRisingInFallingOut() {
    let breath = Breath(minutes: 3)
    #expect(breath.perMinute == 6)
    #expect(breath.length == 180)
    #expect(breath.fill(at: 0) == 0)
    #expect(abs(breath.fill(at: 4.5) - 1) < 1e-9)
    #expect(breath.fill(at: 2) < breath.fill(at: 4))
    #expect(breath.fill(at: 6) > breath.fill(at: 9))
    #expect(abs(breath.fill(at: 10)) < 1e-9)
  }

  @Test func theToneComesInSwellsAndFadesAway() {
    let breath = Breath(minutes: 3)
    #expect(breath.gain(at: -1) == 0 && breath.gain(at: 0) == 0)
    #expect(abs(breath.gain(at: 94.5) - 1) < 1e-9)
    #expect(breath.gain(at: 100) < breath.gain(at: 94.5))
    #expect(breath.gain(at: 170) < breath.gain(at: 160))
    #expect(breath.gain(at: 180) == 0)
    #expect(Breath(minutes: 10).length == 600)
  }

  @Test func theToneIsQuietAtTheBottomOfABreathNeverSilent() {
    let breath = Breath(minutes: 3)
    #expect(abs(breath.gain(at: 100) - 0.2) < 1e-9)
    #expect(abs(breath.gain(at: 104.5) - 1) < 1e-9)
    #expect((10..<165).allSatisfy { breath.gain(at: Double($0)) >= 0.2 - 1e-9 })
  }

  @Test func theChordHoldsItsNotesAndItsWeightsAddUpToOne() {
    let chord = Chord()
    #expect(chord.voices.count == 8)
    #expect(
      chord.voices.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element.hertz) == [
        174.6, 261.6, 349.2, 440.0,
      ])
    #expect(abs(chord.voices[1].hertz - 174.6 * 1.003) < 1e-9)
    #expect(abs(chord.voices.map(\.weight).reduce(0, +) - 1) < 1e-9)
    #expect(chord.voices[0].weight > chord.voices[6].weight)
  }

  // MARK: The night record

  func line(_ at: Date, _ cause: ReconcileCause, on: Bool = true) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: on, changed: false, home: true, inWindow: on, entitled: true,
      active: on ? [BlockID("sleep")] : [], screenTime: true)
  }

  @Test func theRecordSaysWhichHelperPrivately() throws {
    let log = [
      line(date(2026, 11, 17, 22, 15), .windowStart),
      line(date(2026, 11, 17, 22, 17), .helperList),
      line(date(2026, 11, 17, 22, 19), .helperBreathe),
      line(date(2026, 11, 18, 7), .windowEnd, on: false),
      line(date(2026, 11, 18, 22, 15), .windowStart),
      line(date(2026, 11, 19, 7), .windowEnd, on: false),
    ]
    let state = installed()
    let nights = NightFacts.ended(
      log: log, sleep: sleepBlock(), gap: state.gap, after: state.after,
      since: date(2026, 11, 17, 12),
      now: date(2026, 11, 19, 9), calendar: london)
    #expect(nights.map(\.helper) == [.breathe, nil])
    // Nothing else about the night moves: the block screen wasn't touched.
    #expect(nights.first?.stops == 0 && nights.first?.doorAsks == 0)
    let used = try JSONDecoder().decode(
      NightRecord.self,
      from: try #require(NightRecordLine.encode(nights[0], calendar: london, model: stamp)))
    #expect(used.helper == "breathe")
    let none = try #require(NightRecordLine.encode(nights[1], calendar: london, model: stamp))
    #expect(try JSONDecoder().decode(NightRecord.self, from: none).helper == nil)
    let raw = try #require(try JSONSerialization.jsonObject(with: none) as? [String: Any])
    #expect(raw["helper"] is NSNull)
  }
}
