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

  /// A file with no health in it that's kept out of a backup sits in the folder that is, or is marked
  /// by whoever writes it. Of the new ones, only the settings are in one.
  @Test func onlyTheSettingsAreInABackup() {
    let new = Saved.app + Saved.lock + Saved.friends
    #expect(new.filter(\.isInBackup) == [.settings])
    #expect(new.filter { $0.place.isFile && $0.place != .kept } == [.settings, .erasing])
  }

  @Test func theLockOpensItsFilesBeforeAnyone() {
    for saved in Saved.lock { #expect(saved.opens == .always) }
  }

  /// An earlier timer that begins like a new one would be left running.
  @Test func noEarlierNameLooksLikeANewOne() {
    for old in EarlierNames.timers {
      for new in Saved.lockTimers { #expect(!old.hasPrefix(new) && !new.hasPrefix(old)) }
    }
    #expect(!EarlierNames.shields.contains(Saved.lockShield))
    #expect(!EarlierNames.reminders.contains { $0.hasPrefix("message") })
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
