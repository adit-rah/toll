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
      var ownKey = true
      var canBegin = true
      var asked: [Set<String>] = []
    }
    private let kept: Mutex<Kept>

    init(_ answers: [String: BoxAnswer]?) { kept = Mutex(Kept(answers: answers)) }

    func set(_ new: [String: BoxAnswer]?) { kept.withLock { $0.answers = new } }
    func begins(_ can: Bool) { kept.withLock { $0.canBegin = can } }
    var hasOwnKey: Bool { kept.withLock { $0.ownKey } }
    var asked: [Set<String>] { kept.withLock { $0.asked } }

    func erase(_ what: Erased) async -> Bool { true }
    func lookAgain() async -> Set<Erased> { [] }
    func boxes() async -> Set<String>? { kept.withLock { $0.answers.map { Set($0.keys) } } }
    func close(_ boxes: Set<String>) async -> [String: BoxAnswer] {
      kept.withLock { $0.canBegin } ? await goOnClosing(boxes) : [:]
    }
    func goOnClosing(_ boxes: Set<String>) async -> [String: BoxAnswer] {
      kept.withLock { kept in
        kept.asked.append(boxes)
        return (kept.answers ?? [:]).filter { boxes.contains($0.key) }
      }
    }
    func letGo() async -> Bool {
      kept.withLock { $0.ownKey = false }
      return true
    }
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
        let (delete, phone, disk) = try make(["1": one, "2": two])
        let first = await delete.start(at: D.now)
        let isDone = one == .closed && two == .closed
        #expect(first.isDone == isDone && first.canStartAgain, "\(one) \(two)")
        #expect((disk.files[Self.note] == nil) == isDone, "\(one) \(two)")
        // Its own key goes only when nothing is left to ask with it.
        #expect(phone.hasOwnKey == !(one.isKnown && two.isKnown), "\(one) \(two)")
        #expect(await delete.goOn(at: D.now) == (isDone ? nil : first), "\(one) \(two)")
      }
    }
  }

  @Test func eachIsToldAndClosedByItself() async throws {
    let (delete, phone, disk) = try make(["1": .waiting, "2": .noKeys, "3": .elsewhere])
    #expect(await delete.start(at: D.now).ending == .stillGoing)
    phone.set(["1": .closed, "2": .noKeys, "3": .elsewhere])
    #expect(await delete.goOn(at: D.now)?.ending == .couldntCheck)
    delete.understood()
    #expect(await delete.goOn(at: D.now)?.ending == .heldElsewhere)
    #expect(phone.asked.last == ["2", "3"])
    delete.understood()
    #expect(await delete.goOn(at: D.now) == nil)
    #expect(phone.asked.last == ["2"] && disk.files[Self.note] != nil && phone.hasOwnKey)
    phone.set(["2": .closed])
    #expect(await delete.goOn(at: D.now)?.isDone == true)
    #expect(disk.files[Self.note] == nil && !phone.hasOwnKey)
  }

  /// Where it is doesn't change because the keys to ask with went.
  @Test func anAnswerOutlivesTheKeys() async throws {
    let (delete, phone, _) = try make(["1": .elsewhere])
    #expect(await delete.start(at: D.now).ending == .heldElsewhere)
    for later in [BoxAnswer.noKeys, .waiting] {
      phone.set(["1": later])
      #expect(await delete.goOn(at: D.now)?.ending == .heldElsewhere)
    }
    phone.set(["1": .closed])
    #expect(await delete.goOn(at: D.now)?.isDone == true)
  }

  /// Before the phone is first unlocked nobody can look, so there may be boxes.
  @Test func whatCantBeReadIsLookedAtAgain() async throws {
    let (delete, phone, disk) = try make(nil)
    let first = await delete.start(at: D.now)
    #expect(first.ending == .stillGoing && !first.canStartAgain && phone.hasOwnKey)
    #expect(await delete.goOn(at: D.now)?.ending == .stillGoing)
    phone.set(["1": .elsewhere])
    #expect(await delete.goOn(at: D.now)?.ending == .heldElsewhere)
    phone.set([:])
    #expect(await delete.goOn(at: D.now) == nil && disk.files[Self.note] == nil)
  }

  /// Nothing says it's being closed, so later it would look like one they set up again.
  @Test func aClosingThatCouldntBeginIsBegunAgain() async throws {
    let (delete, phone, _) = try make(["1": .waiting])
    phone.begins(false)
    let first = await delete.start(at: D.now)
    #expect(first.ending == .stillGoing && !first.canStartAgain)
    phone.set(["1": .closed])
    #expect(await delete.goOn(at: D.now)?.ending == .stillGoing && phone.asked.isEmpty)
    phone.begins(true)
    #expect(await delete.goOn(at: D.now)?.isDone == true)
  }

  /// A version before this one only wrote down that the box was left.
  @Test func anEarlierNoteIsGoneOnWith() async throws {
    let (delete, phone, disk) = try make(["1": .waiting])
    disk.put(#"{"schema":1,"value":{"asked":1,"left":["box"]}}"#, at: Self.note)
    disk.put("new", at: "/shared/kept/plan.json")
    #expect(await delete.goOn(at: D.now)?.ending == .stillGoing)
    phone.set(["1": .closed])
    #expect(await delete.goOn(at: D.now)?.isDone == true)
    #expect(disk.files["/shared/kept/plan.json"] != nil && disk.files[Self.note] == nil)
  }
}
