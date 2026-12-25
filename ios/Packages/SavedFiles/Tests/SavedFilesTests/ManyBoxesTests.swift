import Foundation
import Synchronization
import Testing

@testable import SavedFiles

/// There can be a sign of more than one box. Each has its own ending, and "done" needs all of them.
struct ManyBoxesTests {
  typealias D = DeleteTests
  private static let note = "/shared/erasing.json"

  /// Everything but boxes goes at once.
  private final class Boxes: ErasingPhone {
    private struct Kept {
      var answers: [String: BoxAnswer]?
      var canBegin = true
    }
    private let kept: Mutex<Kept>

    init(_ answers: [String: BoxAnswer]?) { kept = Mutex(Kept(answers: answers)) }

    func set(_ new: [String: BoxAnswer]?) { kept.withLock { $0.answers = new } }
    func begins(_ can: Bool) { kept.withLock { $0.canBegin = can } }

    func erase(_ what: Erased) async -> Bool { true }
    func names(of what: Erased) async -> [String]? { [] }
    func erase(_ what: Erased, named: [String]) async -> Bool { true }
    func lookAgain() async -> Set<Erased> { [] }
    func deleteBoxes() async -> [String: BoxAnswer]? {
      kept.withLock { $0.canBegin ? $0.answers : nil }
    }
    func goOnClosing() async -> [String: BoxAnswer]? { kept.withLock { $0.answers } }
  }

  private func make(_ answers: [String: BoxAnswer]?) throws -> (
    DeleteEverything, Boxes, PretendDisk
  ) {
    let (disk, phone) = (D.full(), Boxes(answers))
    return (
      try #require(DeleteEverything(phone: phone, shared: D.shared, disk: disk)), phone, disk
    )
  }

  /// Every pair of answers. Only two that are closed are done.
  @Test func doneIsNeverWhatsLeftOver() async throws {
    let all = [BoxAnswer.closed, .elsewhere, .waiting, .noKeys]
    for one in all {
      for two in all {
        let (delete, _, disk) = try make(["1": one, "2": two])
        let first = await delete.start(at: D.now)
        let isDone = one == .closed && two == .closed
        #expect(first.isDone == isDone && first.canStartAgain, "\(one) \(two)")
        #expect((disk.files[Self.note] == nil) == isDone, "\(one) \(two)")
        #expect(await delete.goOn(at: D.now) == (isDone ? nil : first), "\(one) \(two)")
      }
    }
  }

  @Test func eachIsToldOnceAndClosedByItself() async throws {
    let (delete, phone, disk) = try make(["1": .waiting, "2": .noKeys, "3": .elsewhere])
    #expect(await delete.start(at: D.now).ending == .stillGoing)
    delete.understood()
    phone.set(["1": .closed, "2": .noKeys, "3": .elsewhere])
    #expect(await delete.goOn(at: D.now)?.ending == .couldntCheck)
    delete.understood()
    #expect(await delete.goOn(at: D.now)?.ending == .heldElsewhere)
    delete.understood()
    // Without internet, and before the phone is first unlocked, there's nothing new to say.
    for answers in [["2": .noKeys, "3": .elsewhere], ["2": .waiting, "3": .waiting], nil]
      as [[String: BoxAnswer]?]
    {
      phone.set(answers)
      #expect(await delete.goOn(at: D.now) == nil && disk.files[Self.note] != nil)
    }
    phone.set(["2": .closed, "3": .elsewhere])
    #expect(await delete.goOn(at: D.now) == nil && disk.files[Self.note] != nil)
    phone.set(["3": .closed])
    #expect(await delete.goOn(at: D.now)?.isDone == true && disk.files[Self.note] == nil)
  }

  /// Nobody can look, or write down that a box is to be closed. Then everything is gone over again.
  @Test(arguments: [true, false])
  func whatCouldntBeginIsBegunAgain(canRead: Bool) async throws {
    let (delete, phone, disk) = try make(canRead ? ["1": .closed] : nil)
    phone.begins(!canRead)
    for isFirst in [true, false] {
      let result = isFirst ? await delete.start(at: D.now) : await delete.goOn(at: D.now)
      #expect(result?.ending == .stillGoing && result?.canStartAgain == false)
    }
    phone.set(["1": .closed])
    phone.begins(true)
    #expect(await delete.goOn(at: D.now)?.isDone == true && disk.files[Self.note] == nil)
  }

  /// Asked for again, they're told again.
  @Test func deletingAgainTellsAgain() async throws {
    let (delete, _, _) = try make(["1": .elsewhere])
    #expect(await delete.start(at: D.now).ending == .heldElsewhere)
    delete.understood()
    #expect(await delete.goOn(at: D.now) == nil)
    #expect(await delete.start(at: D.now).ending == .heldElsewhere)
    #expect(await delete.goOn(at: D.now)?.ending == .heldElsewhere)
  }
}
