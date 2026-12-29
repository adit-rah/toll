import Alarm
import Foundation
import FriendsDevice
import Guess
import Keeping
import LockSettingsPages
import Promises
import Start
import StartKeepers
import Testing
import Trouble

@testable import BadNightPages
@testable import Evening
@testable import Friends
@testable import HealthPages
@testable import LockRules
@testable import Messages
@testable import PlanEngine
@testable import PostOffice
@testable import QuestionPages
@testable import SavedFiles
@testable import Sealing
@testable import SetupPages
@testable import ShopRules
@testable import SleepRecord
@testable import StartDevice
@testable import SundayPages
@testable import TheDay
@testable import TravelPages
@testable import Trials

/// Everything that's kept comes back from its file as it went in. A field that a type's own
/// `init(from:)` leaves out is lost at the next start, and nothing says so.
struct NothingForgottenTests {
  /// By its name on the one list. A new row needs one here, and a new field has to be filled in.
  static func filled() throws -> [String: [Filled]] {
    let on = Filled(true)
    let waiting = Saved.all.compactMap(\.waiting).map {
      ($0.file.id, [Filled(Made.waiting, format: Format())])
    }
    return [
      "plan.json": [
        Filled(
          PlanContents(Made.state), new: PlanContents(), starts: [State()],
          format: .plan, inside: "state")
      ],
      "messages.json": [Filled(Made.history, new: History(), format: Format(new: History()))],
      "told.json": [Filled(Made.told, new: Told(), format: Format(new: Told()))],
      "all-nights.json": [Filled(Made.allNights, new: AllNights(), format: NightsFile.format)],
      // The home screen's order is kept by a feature, and reads itself.
      "settings.json": [
        Filled(Made.settings, format: Format())
      ],
      "start.json": [Filled(true, format: Format())],
      "setup.json": [Filled(Made.setup, new: SetupKept(), format: Format())],
      "health.json": [Filled(Made.health, new: HealthKept(), format: Format())],
      "choices.json": [Filled(Made.choices, new: SettingsKept(), format: Format())],
      "night.json": [Filled(Made.nightChoices, new: NightChoices.Kept(), format: Format())],
      "sunday.json": [Filled(Made.sunday, new: SundayKept(), format: Format())],
      "view.json": [Filled(Made.view, new: ViewKept(), format: Format())],
      "window-gift.": [Filled(Given(from: .gift))],
      "window-nights": [Filled(Made.nightCount, new: NightCount())],
      "leaving.json": [Filled(Made.leaving, new: LeavingKept(), format: Format())],
      "lock-feel.json": [
        Filled(LockFeel.Kept(vibrate: true, note: true), new: LockFeel.Kept(), format: Format())
      ],
      "asked.json": [
        Filled(
          LockAsked(
            [.init(.setUsual(Made.usual), at: Made.date, tries: 1, no: .notDone)], openedBy: "82"),
          new: LockAsked(),
          format: Format())
      ],
      "phone-said.json": [
        Filled(Made.phoneSaid, new: PhoneSaid(), format: Format(new: PhoneSaid()))
      ],
      "kept-times.json": [Filled(Made.keptTimes, format: Format())],
      "zone-said.json": [
        Filled(
          ZoneSaid(night: Made.night, zone: "Asia/Tokyo"),
          new: ZoneSaid(night: Night(year: 1, month: 1, day: 1), zone: ""), format: Format())
      ],
      "trials.json": [Filled(try Made.trials(), new: Trials(), format: TrialsKeeper.format)],
      "day.json": [Filled(Made.day, new: DayKept(), format: Format())],
      "calendar.json": [
        Filled(
          CalendarAnswers(declined: true, offered: true, saidWeek: Made.night),
          new: CalendarAnswers(), format: Format())
      ],
      "bad-night.json": [Filled(Made.roughDay, new: RoughDayKeeper.Kept(), format: Format())],
      "alarm.json": [Filled(Made.alarm, new: AlarmChoices(), format: Format())],
      "evening.json": [Filled(Made.evening, new: EveningKept(), format: Format())],
      "guesses.json": [Filled(Made.guesses, new: GuessBook(), format: Format(new: GuessBook()))],
      "zones.json": [Filled(Made.zones, new: ZoneLog(), format: Format())],
      "upkeep.json": [Filled(Made.upkeep, format: Format())],
      "erasing.json": [Filled(Made.eraseNote, format: Format())],
      "erasing-ready.json": [Filled(Made.eraseNote, format: Format())],
      "lock.json": [lockBook],
      "lock-beside.json": [lockBook],
      "lock-spare.json": [Filled(Made.lockSpare)],
      "friends.json": [
        Filled(
          Made.friendsList, new: Circle(), starts: [Made.newPerson], format: .friendsList)
      ],
      "post.box": [Filled(Made.boxState)],
      "post.keys.": [Filled(Made.madeKeys)],
      "post.off.": [on],
      "post.closing.": [on],
      "post.friend.": [Filled(Made.remembered, new: Remembered(Made.newPerson))],
      "post.link.": [Filled(Made.link)],
      "post.removed.": [Filled(Made.removal)],
      "post.device": [Filled(Made.device)],
      "post.outbox": [Filled(Made.outbox, new: PostOffice.Outbox())],
      "post.inbox": [Filled(try Made.inbox(), new: Inbox())],
    ].merging(waiting) { $1 }
  }

  /// `isUnsure` must stay out of the file. It says that iPhone called for a timer and then named none,
  /// so nothing may lean on the timers known from before. It's true or false of one wake only, and each
  /// wake works it out. Read back from an earlier one, it would have the lock trust timers that are
  /// gone, or do without those that are there.
  private static let lockBook = Filled(
    Made.lockBook, new: LockBook(),
    unkept: ["LockBook.timers.isUnsure": "It's about one wake, and each works it out"],
    saves: .theLock)

  /// Kept, and with no fields to lose.
  private static let hasNoFields = [
    "phone.mark": "One word",
    "opening": "One short line, which it takes apart itself",
    "lock-looking": "Who looks now. Unread, it counts as a look cut off",
    "lock-out": "One word, the name of a timer",
    "lock-line": "One number, the time of a tap",
    "lock.aside-": "A lock file as it was found",
    "shared-window": "A picture or a film, which nothing reads back",
  ]

  /// Written again at every wake or opening, changed or not. The widget says less when it can't read
  /// one, so one from an earlier version costs nothing.
  private static let writtenAgain: Set = [
    "widget-answer.json", "widget-day.json", "friends-widget.json",
  ]

  /// On the list before anything writes them. The code that opens one names its row, and that ends the
  /// wait.
  private static func isWaiting(_ name: String, in code: [Code]) -> Bool {
    guard ["setup.json", "health.json"].contains(name) else { return false }
    let row = name.dropLast(".json".count)
    return !code.contains { file in
      file.text.contains("AnswersFile")
        && file.text.matches(of: /AnswersFile(?:<.*>)?\(\s*\.(\w+)/).contains { $0.output.1 == row }
    }
  }

  @Test func everyFieldComesBack() throws {
    for (name, values) in try Self.filled().sorted(by: { $0.key < $1.key }) {
      for value in values { #expect(value.faults().faults == [], "\(name)") }
    }
  }

  @Test func everythingOnTheListIsTried() throws {
    let filled = try Self.filled()
    // Those are only read, and never written again.
    let old = Set((Saved.earlier + Saved.phoneTest).map(\.id))
    let kept = Saved.all.filter {
      !old.contains($0.id)
        && ($0.place.isFile || $0.place == .keychain || $0.place == .iCloudKeychain)
    }
    let code = try Code.ofTheApp()
    for saved in kept {
      let name = saved.file.id
      #expect(
        filled[name] != nil || Self.hasNoFields[name] != nil || Self.writtenAgain.contains(name)
          || Self.isWaiting(name, in: code),
        "\(name) needs a filled-in value")
    }
    #expect(Set(filled.keys).isSubset(of: kept.map(\.file.id)))
  }

  /// Types that say themselves how they're read are where a field is forgotten.
  @Test func everyTypeThatReadsItselfIsTried() throws {
    let met = try Self.filled().values.joined().reduce(into: Set<String>()) {
      $0.formUnion($1.faults().met)
    }
    let code = try Code.ofTheApp()
    let own = code.flatMap(\.readThemselves)
    #expect(own.count > 6)
    // Each holds one value, or nothing when it can't be read.
    let wrappers: Set = ["Maybe", "Readable", "Entry", "Lossy"]
    // What's around a value in its file. It's only read, and the version is written with the value.
    let around: Set = ["FileHead"]
    // Any file taken apart, to be put together again. It's read back as the file's own type.
    let taken: Set = ["Field"]
    for name in Set(own).subtracting(wrappers).subtracting(around).subtracting(taken) {
      #expect(met.contains { $0.hasSuffix(".\(name)") }, "\(name) is in no filled-in value")
    }
  }

  // MARK: The check itself

  private struct Forgetful: Codable {
    var kept = 0
    var lost: Int?
    var on = true
    init(kept: Int, lost: Int?, on: Bool) { (self.kept, self.lost, self.on) = (kept, lost, on) }
    init(from decoder: any Decoder) throws {
      let box = try decoder.container(keyedBy: CodingKeys.self)
      kept = try box.decodeIfPresent(Int.self, forKey: .kept) ?? 0
      on = try box.decodeIfPresent(Bool.self, forKey: .on) ?? true
    }
  }
  private struct Holder: Codable { var all: [String: [Forgetful]] }

  @Test func aFieldThatIsNeverReadIsFound() {
    let one = Forgetful(kept: 1, lost: 2, on: false)
    #expect(
      Filled(Holder(all: ["a": [one]])).faults().faults
        == ["Holder.all.a.0.lost was 2, and came back nil"])
  }

  @Test func aFieldLeftAsItStartsIsFound() {
    #expect(
      Filled(Forgetful(kept: 0, lost: nil, on: true)).faults().faults == [
        "Forgetful.kept is still 0", "Forgetful.lost is still nil", "Forgetful.on is still true",
      ])
    #expect(Filled(Holder(all: [:])).faults().faults == ["Holder.all is still empty"])
  }

  private struct Versioned: Codable {
    var schema = 1
    var on = false
  }

  @Test func aMadeUpVersionIsFound() {
    #expect(
      Filled(Versioned(schema: 9, on: true), new: Versioned()).faults().faults
        == ["Versioned.schema is made up"])
    #expect(Filled(Versioned(on: true), new: Versioned()).faults().faults == [])
  }

  @Test func anExceptionThatIsKeptAfterAllIsFound() {
    #expect(
      Filled(Made.lockSpare, unkept: ["LockSpare.until": "Why"]).faults().faults
        == ["LockSpare.until is kept now, so it's no exception"])
  }

  @Test func howATypeReadsItselfIsFound() {
    let text = """
      struct Outer: Codable {
        struct Inner: Codable {
          var a = 1
          private enum CodingKeys: String, CodingKey { case a }
        }
      }
      extension Outer.Other {
        init(from decoder: any Decoder) throws {}
      }
      """
    #expect(Code(path: "A.swift", text: text).readThemselves == ["Inner", "Outer.Other"])
  }
}
