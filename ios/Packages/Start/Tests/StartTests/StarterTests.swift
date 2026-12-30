import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

private func start(_ phone: PretendStart) async -> Started {
  await Starter(phone).start(at: now, in: calendar)
}

private func phone(_ edit: (inout Phone) -> Void) -> PretendStart {
  var made = Phone()
  edit(&made)
  return PretendStart(made)
}

@Suite struct OrderTests {
  @Test func everyStepRunsInOrder() async {
    let pretend = PretendStart()
    let app = await start(pretend)
    // Clearing the earlier app away is tidying, and has no place in the order.
    #expect(
      pretend.asked.filter { $0 != "clear" } == [
        "folders", "deletion", "lock", "read", "nights", "places", "look 1798140000", "keep",
        "all nights", "plan", "messages", "friends",
      ])
    for _ in 0..<500 where !pretend.asked.contains("clear") {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(pretend.asked.contains("clear"))
    #expect(app.off.isEmpty)
    #expect(app.maySetUp)
    #expect(app.lock != nil && app.plan != nil && app.messages != nil && app.friends != nil)
  }

  @Test func theNewLockGetsWhatTheEarlierOneHad() async {
    let pretend = PretendStart()
    _ = await start(pretend)
    let expected = PretendStart.earlierApp(isSetUp: true).handOver(at: now, in: calendar)
    #expect(pretend.phone.began == .earlier(expected))
    #expect(expected.chosen.usual != nil)
    #expect(!pretend.phone.oldReminders && !pretend.phone.oldPlaces)
  }

  @Test func itComesOverOnce() async {
    let first = PretendStart()
    _ = await start(first)
    let second = PretendStart(first.phone)
    _ = await start(second)
    #expect(!second.asked.contains("read"))
    #expect(second.phone == first.phone)
  }

  @Test(arguments: [Phone.Read.unfinished, .nothing])
  func withNothingToBringTheLockStartsEmpty(_ read: Phone.Read) async {
    let pretend = phone { $0.earlier = read }
    let app = await start(pretend)
    #expect(pretend.phone.began == .nothing)
    #expect(app.off.isEmpty)
  }

  @Test func aLockThatStandsInLeavesTheEarlierAppAlone() async {
    let pretend = phone { $0.seat = .standIn }
    let app = await start(pretend)
    #expect(app.lock != nil)
    #expect(pretend.phone.began == nil)
    #expect(pretend.phone.oldReminders && pretend.phone.oldPlaces)
    #expect(!pretend.asked.contains("read"))
  }

  @Test func whileTheLockStandsInNothingMadeUpIsKept() async {
    let pretend = phone { $0.seat = .standIn }
    _ = await start(pretend)
    #expect(pretend.asked.contains("made-up plan") && pretend.asked.contains("made-up messages"))
    #expect(!pretend.asked.contains("plan") && !pretend.asked.contains("messages"))
  }

  @Test func onlyTheRealLocksNightsAreKept() async {
    let pretend = phone { $0.seat = .standIn }
    _ = await start(pretend)
    #expect(!pretend.asked.contains("all nights"))
  }

  @Test func theLockLooksAtEveryReturnToTheFront() async {
    let pretend = PretendStart()
    let starter = Starter(pretend)
    _ = await starter.start(at: now, in: calendar)
    _ = await starter.start(at: now, in: calendar)
    #expect(pretend.looks == 2)
    #expect(pretend.asked.filter { $0 == "read" }.count == 1)
  }

  @Test func askedTwiceAtOnceItRunsOnce() async {
    let pretend = PretendStart()
    let starter = Starter(pretend)
    async let one = starter.start(at: now, in: calendar)
    async let two = starter.start(at: now, in: calendar)
    _ = await (one, two)
    _ = await starter.start(at: now, in: calendar)
    #expect(pretend.asked.filter { $0 == "read" }.count == 1)
    // Once for the two at once, and once for the return to the front.
    #expect(pretend.asked.filter { $0 == "folders" }.count == 2)
    #expect(pretend.asked.filter { $0 == "plan" }.count == 1)
  }
}

@Suite struct FailureTests {
  @Test func withoutTheCoveredFolderNothingAboutHealthIsKept() async {
    let pretend = phone { $0.covers = false }
    let app = await start(pretend)
    #expect(app.off == [.folders, .plan, .messages])
    #expect(app.lock != nil && app.friends != nil)
    #expect(!pretend.asked.contains("plan"))
  }

  @Test func anUnfinishedDeletionStartsNothing() async {
    let pretend = phone {
      $0.erasing = Erased.allCases
      $0.filesGo = false
    }
    let app = await start(pretend)
    #expect(!app.maySetUp)
    #expect(app.off == [.deletion, .lock, .plan, .messages, .friends])
    #expect(app.lock == nil && app.plan == nil && app.messages == nil && app.friends == nil)
    #expect(pretend.asked == ["folders", "deletion", "let go"])
  }

  @Test func aBoxStillThereIsToldAndStopsNothingElse() async {
    let pretend = phone {
      $0.erasing = Erased.allCases
      $0.boxGoes = false
    }
    let app = await start(pretend)
    #expect(app.off.isEmpty && app.deletion == .stillGoing)
    #expect(app.maySetUp)
    #expect(app.stays == [.erasing] + Saved.waitsForBox)
    #expect(app.lock != nil && app.plan != nil)
  }

  @Test func aLockThatCannotBeStartedLeavesTheRestOfTheAppOpen() async {
    let app = await start(phone { $0.seat = .none })
    #expect(app.off == [.lock, .plan, .messages])
    #expect(app.friends != nil)
  }

  @Test func anEarlierFileThatIsShutChangesNothingAndIsAskedAgain() async {
    let pretend = phone { $0.earlier = .shut }
    let starter = Starter(pretend)
    let app = await starter.start(at: now, in: calendar)
    #expect(app.off == [.handOver, .lock, .plan, .messages])
    #expect(pretend.phone == phone { $0.earlier = .shut }.phone)
    _ = await starter.start(at: now, in: calendar)
    #expect(pretend.asked.filter { $0 == "read" }.count == 2)
  }

  @Test func aLostEarlierFileIsSaidAndTheLockStillBegins() async {
    let pretend = phone { $0.earlier = .lost }
    let app = await start(pretend)
    #expect(app.off == [.handOver])
    #expect(pretend.phone.began == .nothing)
    #expect(app.lock != nil)
  }

  @Test func aBeginningThatIsNotSavedKeepsTheEarlierReminders() async {
    let pretend = phone { $0.saves = false }
    let app = await start(pretend)
    #expect(app.off.isSuperset(of: [.handOver, .lock]))
    #expect(app.lock == nil)
    #expect(pretend.phone.oldReminders)
  }

  @Test(arguments: [AppPart.plan, .messages, .friends])
  func eachLaterPartFailsByItself(_ part: AppPart) async {
    let app = await start(
      phone {
        $0.hasPlan = part != .plan
        $0.hasMessages = part != .messages
        $0.hasFriends = part != .friends
      })
    // Messages say what the plan says.
    #expect(app.off == (part == .plan ? [.plan, .messages] : [part]))
    #expect(app.lock != nil)
  }
}

@Suite struct CutOffTests {
  static let phones: [Phone] = [
    Phone(),
    Phone(erasing: Erased.allCases),
    Phone(earlier: .lost),
    Phone(earlier: .nothing),
    Phone(isEarlier: false, oldReminders: false, oldPlaces: false),
  ]

  /// Killed after any number of changes, the next launch ends where one that was left alone does.
  @Test(arguments: phones, 0..<5)
  func theNextLaunchFinishesIt(_ before: Phone, after steps: Int) async {
    let whole = PretendStart(before)
    _ = await start(whole)
    let cut = PretendStart(before, dyingAfter: steps)
    _ = await start(cut)
    let next = PretendStart(cut.phone)
    let app = await start(next)
    #expect(next.phone == whole.phone)
    #expect(app.off.isSubset(of: [.handOver]))
  }
}
