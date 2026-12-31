import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import HealthPages

@Suite struct HealthPageTests {
  @Test func theWordsPass() {
    #expect(WordCheck.findings(in: HealthWords.self).isEmpty)
  }

  @Test func theRobotFindsNothing() {
    let robot = Robot(Health.self)
    #expect(robot.faults.sorted() == [])
    #expect(robot.opens.isEmpty)
  }

  @Test func answeringTheSignsKeepsThatTheyWereAsked() {
    var now = Snapshot.standIn(People.insomnia)
    var state = Health.State()
    for case .send(.own(let command)) in Health.tap(
      .tap("no-signs"), on: .healthSigns, &state, now)
    {
      let kept = now.own.keepHealth(command)
      #expect(kept)
    }
    #expect(now.own[.health]?.asked == true)
  }

  /// "Most days" sleepy ends at a doctor even when no sign is ticked.
  @Test func sleepyMostDaysEndsAtADoctor() {
    var state = Health.State()
    let now = Snapshot.standIn(People.insomnia)
    let steps = Health.tap(.tap("no-signs"), on: .signsWhenSleepy, &state, now)
    #expect(steps.last == .go(.seeADoctor))
  }

  /// The line over the title is drawn for one sign. It's never said of a tick it doesn't name.
  @Test(arguments: HealthSign.allCases)
  func onlySnoringIsSaidBackOverTheTitle(_ sign: HealthSign) {
    var state = Health.State()
    state.signs = [sign]
    let page = Health.page(.seeADoctor, state, .standIn(People.insomnia))
    #expect(page.above?.text == (sign == .snores ? "You chose “Loud snoring”." : nil))
    #expect(page.wayOut == .back)
    state.signs = Set(HealthSign.allCases)
    #expect(Health.page(.seeADoctor, state, .standIn(People.insomnia)).above == nil)
  }

  // MARK: - Notes for a doctor

  static func notes() -> Snapshot {
    var now = Snapshot.standIn(People.losesTrack)
    // Unlocked at 3:10, at 2:50 and at 6:59 am, and once a night too long ago to count.
    let times = [30: TimeOfDay(4), 20: .init(3, 10), 10: .init(2, 50), 1: .init(6, 59)]
    now.nights = (1...30).reversed().map { ago in
      let night = now.night.adding(-ago, in: now.calendar)
      let at = times[ago].flatMap { night.date(at: $0, in: now.calendar) }
      return NightRecord(
        night: night, planned: nil, start: .onTime, end: .onTime, unlocks: at == nil ? 0 : 1,
        version: 1, unlockedAt: [at].compactMap { $0 })
    }
    return now
  }

  @Test func theyHoldOnlyWhatIsSeenAndLeftIn() {
    let now = Self.notes()
    var state = Health.State()
    #expect(Health.value(of: .lateUnlocks, now)?.text == "2 of 28")
    // Nothing about them goes in until they turn it on.
    #expect(Health.shared(state, now) == [])
    #expect(Health.page(.doctorNotes, state, now).main?.enabled == false)
    _ = Health.tap(.toggle("lateUnlocks", true), on: .doctorNotes, &state, now)
    _ = Health.tap(.type("words", "  I wake at four. "), on: .doctorNotes, &state, now)
    let steps = Health.tap(.tap("share"), on: .doctorNotes, &state, now)
    #expect(
      steps == [
        .share(
          .notes([
            "Notes for your appointment",
            "Made with \(AppName.current), a phone app. \(AppName.current) can’t diagnose anything.",
            "Unlocked apps after 3:00\u{a0}am: 2 of 28", "In my words",
            "I wake at four.",
          ]))
      ])
    _ = Health.tap(.toggle("lateUnlocks", false), on: .doctorNotes, &state, now)
    _ = Health.tap(.type("words", " "), on: .doctorNotes, &state, now)
    #expect(Health.page(.doctorNotes, state, now).main?.enabled == false)
    #expect(Health.tap(.tap("share"), on: .doctorNotes, &state, now).isEmpty)
  }

  /// When they sleep stays hidden here too, for someone the plan hides it from.
  @Test func theySayNothingThatIsNotKnown() {
    var now = Snapshot.standIn(People.insomnia)
    now.facts = Facts()
    now.nights = []
    let page = Health.page(.doctorNotes, Health.State(), now)
    #expect(!page.parts.contains { if case .rows = $0 { true } else { false } })
  }

  @Test func whatTheyTickedIsGoneWhenThePageCloses() {
    let now = Snapshot.standIn()
    #expect(Health.start(.healthCheck, now) == Health.State())
  }

  @Test func anotherVersionsFileIsRead() throws {
    let kept = HealthKept()
    #expect(try JSONDecoder().decode(HealthKept.self, from: JSONEncoder().encode(kept)) == kept)
    // As the first version writes it, and with nothing in it.
    let first = try JSONDecoder().decode(HealthKept.self, from: Data(#"{"askedSigns":true}"#.utf8))
    #expect(first.askedSigns)
    #expect(try JSONDecoder().decode(HealthKept.self, from: Data("{}".utf8)) == HealthKept())
    var own = OwnState()
    #expect(!own.keepHealth(try OwnCommand("setup", kept)))
  }
}
