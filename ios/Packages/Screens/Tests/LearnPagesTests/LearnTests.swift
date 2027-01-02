import Foundation
import Pages
import Promises
import StandIns
import Testing
import Words

@testable import LearnPages

@Suite struct LearnTests {
  static func at(_ person: Person = People.losesTrack) -> Snapshot { .standIn(person) }

  /// Every stop someone sees, by tapping "Next".
  static func walk(_ now: Snapshot) -> [Page] {
    var state = Learn.State()
    var pages = [Learn.page(.howSleepWorks, state, now)]
    while pages.last?.main?.id == "next", pages.count < 10 {
      #expect(Learn.tap(.tap("next"), on: .howSleepWorks, &state, now) == [])
      pages.append(Learn.page(.howSleepWorks, state, now))
    }
    return pages
  }

  static func said(_ page: Page) -> [String] {
    page.parts.flatMap { part -> [String] in
      switch part {
      case .bigTime(let above, let value, _, _, _): [above.text, value.text]
      case .heading(let words), .words(let words): [words.text]
      default: []
      }
    }.map { $0.replacingOccurrences(of: "\u{a0}", with: " ") }
  }

  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: LearnWords.self) == [])
    #expect(WordCheck.findings(in: HelpWords.self) == [])
  }

  /// The plan can be behind the lock, such as when tonight's lock was moved.
  @Test func theLocksStopSaysTheLocksOwnTime() {
    func lock(_ now: Snapshot) -> String? { Stop.of(.lock, now)?.value.text }
    var now = Self.at()
    #expect(lock(now) == "11:10\u{a0}pm")
    let span = now.lock.span.map { Span(lock: $0.lock + 1800, unlock: $0.unlock) }
    now.lock = LockStatus(
      now.lock.state, span: span, apps: now.lock.apps, unlocksLeft: nil, version: 0)
    #expect(lock(now) == "11:40\u{a0}pm")
    now.lock = LockStatus(
      .locked(Locked(since: now.now, early: true)), span: span, apps: 6, unlocksLeft: nil,
      version: 0)
    #expect(lock(now) == nil)
  }

  @Test func thePicturesPersonSeesThePicturesWords() {
    let pages = Self.walk(Self.at())
    #expect(
      pages.map(Self.said) == [
        [
          "Wake up at", "7:00 am", "Your morning helps set your night.",
          "Getting up at about the same time each day can make evenings easier.",
          "Dusk can wake you at 7:00 am.",
        ],
        [
          "Go outside by", "7:30 am", "Daylight tells your body it’s morning.",
          "Daylight in the morning is linked with earlier nights. "
            + "If it’s still dark, go when it’s light.",
          "Your Home Screen will remind you.",
        ],
        [
          "Last coffee by", "2:50 pm", "A lot of coffee can last until bedtime.",
          "On average it takes about 9 hours to stop cutting into sleep. "
            + "A small cup early in the afternoon may not matter.",
          "Dusk counts back from your own night.",
        ],
        [
          "Dim the lights at", "10:40 pm", "Low light tells your body it’s night.",
          "One small lamp is plenty. Bright light in the evening can keep you up.",
          "Dusk’s own screens get darker too.",
        ],
        [
          "Apps lock at", "11:10 pm", "Dusk does this part for you.",
          "You said you lose track of time on your phone. At 11:10 pm it’s taken care of.",
          "6 apps lock. Phone calls always work.",
        ],
        [
          "Asleep around", "11:40 pm", "This is where extra sleep comes from.",
          "Mornings are hard to move. An earlier night can give you more sleep. "
            + "Go to bed when you feel sleepy, not before.",
          "When you’re ready, Dusk moves things 15 minutes at a time.",
        ],
        [
          "If you’re awake at", "3:10 am", "A bad night is OK.",
          "If you’re awake for a while, get up and do something quiet. "
            + "Then get up at your usual time. Most bad nights pass.",
          "Dusk keeps your usual plan for tomorrow.",
        ],
      ])
    #expect(pages.dropLast().allSatisfy { $0.others.map(\.label.text) == ["Skip to my plan"] })
    #expect(pages.last?.main?.label.text == "See my plan")
    #expect(pages.allSatisfy { $0.layout == .view && $0.flow == .learning && $0.picture == nil })
  }

  @Test(arguments: People.all) func everyTimeMatchesThePlan(person: Person) {
    let now = Self.at(person)
    let lines: [Stop.Kind: PlanLineKind] = [
      .goOutside: .goOutside, .coffee: .lastCoffee, .dimLights: .dimLights, .lock: .lock,
    ]
    let stops = Stop.all(now)
    #expect(!stops.isEmpty)
    for stop in stops {
      if let line = lines[stop.kind] {
        #expect(stop.time == now.plan?.line(line)?.time, "\(person.id) \(stop.kind)")
      } else {
        #expect(person.situation.isDisjoint(with: Stop.noSleepTimes), "\(person.id)")
        let expected =
          switch stop.kind {
          case .wake: person.awake
          case .asleep: person.asleep
          default: person.asleep.adding(210)
          }
        #expect(stop.time == expected, "\(person.id) \(stop.kind)")
      }
      #expect(stop.value.text == Format.time(stop.time))
    }
    // Any time inside a sentence is that stop's own.
    for (stop, page) in zip(stops, Self.walk(now)) {
      for said in Self.said(page).joined(separator: " ").matches(of: /\d{1,2}:\d{2} [ap]m/) {
        #expect(
          String(said.output)
            == Format.time(stop.time).replacingOccurrences(of: "\u{a0}", with: " "))
      }
    }
  }

  @Test func aLineThePlanLeavesOutHasNoStop() {
    #expect(!Stop.all(Self.at(People.sleepsFine)).contains { $0.kind == .coffee })
    #expect(Stop.all(Self.at(People.shiftWorker)).map(\.kind) == [.lock])
    #expect(Stop.all(Self.at(People.insomnia)).map(\.kind) == [.lock])
    #expect(!Self.said(Self.walk(Self.at(People.sleepsFine))[3]).joined().contains("You said"))
  }

  @Test func someoneWhoSleepsByDayHearsNothingAboutMornings() {
    var person = People.typedTimes
    person.asleep = TimeOfDay(9)
    person.awake = TimeOfDay(16)
    person.drinksCoffeeLate = true
    let stops = Stop.all(Self.at(person))
    #expect(stops.map(\.kind) == [.coffee, .lock])
    #expect(stops.map(\.time) == [TimeOfDay(0, 10), TimeOfDay(8, 30)])
  }

  @Test func whileItsDarkOnWakingNoTimeIsGiven() {
    var now = Self.at()
    now.plan = Plan(
      lines: [
        PlanLine(.goOutside, at: nil, reason: .afterWaking(minutes: 30)),
        PlanLine(.unlock, at: TimeOfDay(6), reason: .usualWaking),
      ], from: .typed)
    let stop = Stop.of(.goOutside, now)
    #expect(stop.map { "\($0.above.text) \($0.value.text)" } == "Go outside when it’s light")
  }

  @Test func someoneWhoCantGetOutIsToldTheCurtains() {
    var now = Self.at()
    now.facts[.opensCurtains] = Fact(true, source: .told, asOf: now.now)
    let stop = Stop.of(.goOutside, now)
    #expect(stop?.above.text == "Open the curtains")
    #expect(stop?.words?.text.contains("go when") != true)
  }

  @Test func withNoTimesItAsksForThem() {
    var now = Self.at()
    now.plan = nil
    now.facts = Facts()
    let page = Learn.page(.howSleepWorks, .init(), now)
    #expect(page.lead?.text == "It goes through a day at your own times. Add them to begin.")
    var state = Learn.State()
    #expect(Learn.tap(.tap("times"), on: .howSleepWorks, &state, now) == [.go(.typeTimes)])
  }

  @Test func aPlanThatCantBeReadIsntTakenForNone() {
    for (state, says) in [
      (PlanState.reading, "Your plan is still being read."),
      (.unreadable, "Your plan can’t be read just now. Dusk tries again each time you open it."),
    ] {
      var now = Self.at()
      now.planState = state
      let page = Learn.page(.howSleepWorks, .init(), now)
      #expect(page.lead?.text == says && page.main == nil)
    }
  }

  @Test func noLockIsPromisedWhenNoneIsComing() {
    for state in [LockState.paused(.chosen, until: nil), .skipped, .broken(.accessOff)] {
      let now = Snapshot.standIn(state: state)
      #expect(!Stop.all(now).contains { $0.kind == .lock }, "\(state)")
      let shifts = Snapshot.standIn(People.shiftWorker, state: state)
      let page = Learn.page(.howSleepWorks, .init(), shifts)
      #expect(page.lead?.text == "It goes through your day once your apps are set to lock.")
    }
  }

  /// Their own times, the lock and coffee stay. Nothing tells them to get up, or to sleep less or
  /// earlier.
  @Test func aYesToTheHealthQuestionTakesTheAdviceAway() {
    for person in People.all {
      var now = Self.at(person)
      now.situation.insert(.healthCaution)
      let pages = Self.walk(now) + [Learn.page(.helpWithSleep, .init(), now)]
      let all = pages.flatMap(Self.said).joined(separator: " ")
      for advice in ["get up", "earlier night", "Go to bed", "moves things", "Go back to bed"] {
        #expect(!all.localizedCaseInsensitiveContains(advice), "\(person.id): \(advice)")
      }
      #expect(all.contains("Apps lock at"))
      #expect(all.contains("talk to a doctor"))
    }
  }

  @Test func troubleSleepingShowsNoSleepTime() {
    for situation in [Situation.troubleSleeping, .justTheLock, .newBaby, .shifts] {
      var now = Self.at()
      now.situation = situation
      let kinds = Stop.all(now).map(\.kind)
      #expect(Set(kinds).isDisjoint(with: [.wake, .asleep, .awakeAtNight]))
    }
  }

  @Test func helpIsThePicture() {
    let page = Learn.page(.helpWithSleep, .init(), Self.at())
    #expect(page.title?.text == "Help with sleep")
    #expect(
      [page.lead?.text.replacingOccurrences(of: "\u{a0}", with: " ")].compactMap { $0 }
        + Self.said(page) == [
          "Dusk isn’t a treatment for insomnia or any other sleep disorder.",
          "If trouble sleeping keeps coming back, talk to a doctor.\nAsk about CBT-I.",
          "If you’re lying awake, get up for a while. Go back to bed when you’re sleepy.",
        ])
    #expect(
      Self.rows(page).map(\.name.text) == [
        "What to do when I can’t sleep", "Choose what the voice names", "Use just the lock",
        "Notes for your appointment",
      ])
  }

  static func rows(_ page: Page) -> [Row] {
    page.parts.flatMap { part -> [Row] in if case .rows(let rows) = part { rows } else { [] } }
  }

  @Test func notesForAnAppointmentAreReachedFromHelp() {
    var state = Learn.State()
    let steps = Learn.tap(.tap("notes"), on: .helpWithSleep, &state, Self.at())
    #expect(steps == [.go(PageID("doctor-notes"))])
  }
}
