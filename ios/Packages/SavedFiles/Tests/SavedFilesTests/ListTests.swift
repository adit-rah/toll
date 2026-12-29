import EarlierFiles
import Foundation
import Messages
import PlanEngine
import Promises
import Testing

@testable import SavedFiles

struct ListTests {
  @Test func nothingIsOnItTwice() {
    let ids = Saved.all.map(\.id)
    #expect(Set(ids).count == ids.count)
    #expect(Saved.all.allSatisfy { !$0.file.holds.isEmpty })
    let names = Saved.all.filter(\.place.isFile).compactMap(\.name.text)
    #expect(!names.contains { $0.isEmpty })
  }

  /// A part says what its own file holds, and the list says the same.
  @Test func itAgreesWithTheParts() {
    #expect(Saved.plan.file == Planner.savedFile)
    #expect(Saved.messages.file == History.file)
  }

  @Test func nothingAboutHealthLeavesThePhone() {
    for saved in Saved.all where saved.file.aboutHealth {
      #expect(!saved.isInBackup && saved.place.isFile, "\(saved.id)")
    }
  }

  /// Of all the files there are. One that isn't in the kept folder is marked when it's written, and the
  /// earlier app's at the first launch.
  @Test func onlyTheSettingsAreInABackup() {
    let new = Saved.ours + Saved.lock + Saved.friends
    #expect(Saved.all.filter { $0.place.isFile && $0.isInBackup } == [.settings])
    #expect(!new.contains { $0 != .settings && $0.isInBackup })
  }

  @Test func theLockOpensItsFilesBeforeAnyone() {
    for saved in Saved.lock { #expect(saved.opens == .always) }
  }

  /// Sleep from Apple Health is in these, and so is what someone said about theirs.
  @Test func whatIsAboutHealthSaysSo() {
    let names = Saved.all.filter(\.file.aboutHealth).map(\.file.id)
    #expect(
      names.sorted() == [
        "bad-night.json", "choices.json", "guesses.json", "health.json", "model.json",
        "nights.jsonl", "plan.json",
        "setup-draft.json", "setup.json", "trials.json", "waiting-bad-night.json",
        "waiting-choices.json", "waiting-guesses.json", "waiting-health.json", "waiting-plan.json",
        "waiting-setup.json",
        "waiting-trials.json", "widget-day.json",
      ])
  }

  /// A gift is owned, and all else the app keeps goes.
  @Test func onlyGiftsOutlastDeleting() {
    #expect(Saved.outlasting.map(\.id) == ["iCloudKeychain/window-gift."])
    #expect(Saved.outlasting.allSatisfy { $0.file.kept == .always && $0.outlasts != nil })
  }

  /// An earlier timer that begins like a new one would be left running.
  @Test func noEarlierNameLooksLikeANewOne() {
    for old in EarlierNames.timers {
      for new in Saved.lockTimers { #expect(!old.hasPrefix(new) && !new.hasPrefix(old)) }
    }
    #expect(Saved.shieldNames.contains("lock") && Saved.shieldNames.contains("lock.19"))
    #expect(Set(EarlierNames.shields).isDisjoint(with: Saved.lockShields))
    #expect(!EarlierNames.reminders.contains { $0.hasPrefix("message") })
  }

  /// iPhone can't list what holds apps shut, so whatever isn't named here would stay shut for good.
  @Test func everyShieldIsClearedByName() {
    for saved in Saved.all where saved.place == .shields {
      #expect(Saved.shieldNames.contains(where: saved.name.covers), "\(saved.id)")
    }
    #expect(Set(Saved.shieldNames).count == Saved.shieldNames.count)
    #expect(Saved.shieldNames.count <= 50)
  }

  @Test func theLocksOwnNamesAreOnIt() {
    for name in [
      "lock.json", "lock-spare.json", "lock-beside.json", "lock-looking", "lock-line",
      "lock-out",
      "widget-answer.json",
      "lock.aside-1",
      "lock.aside-1.json", "lock.aside-1800000000.json",
    ] { #expect(Saved.owner(ofFileNamed: name, in: .kept) != nil, "\(name)") }
    #expect(Saved.lockTimers.contains { "retry.25.9.0.0-25.11.0.0.0".hasPrefix($0) })
  }

  @Test func aCopyKeptAsideBelongsToItsFile() {
    for name in ["plan.json", "plan.json.new", "plan.aside-1.json", "plan.aside-12.json"] {
      #expect(Saved.owner(ofFileNamed: name, in: .kept) == .plan)
    }
    for name in ["plan.txt", "plan.aside-.json", "myplan.json", "plan.aside-1.txt"] {
      #expect(Saved.owner(ofFileNamed: name, in: .kept) == nil)
    }
    #expect(Saved.owner(ofFileNamed: "state.unreadable-1700000000.json", in: .shared) != nil)
  }
}
