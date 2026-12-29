import Foundation
import Promises
import Synchronization
import Testing

@testable import SavedFiles
@testable import StartDevice

private let now = Date(timeIntervalSince1970: 1_798_140_000)

/// What's on a made-up iPhone, from before or set up since.
private final class Things: Sendable {
  private let state = Mutex((new: Set<Erased>(), lost: [Erased]()))
  var lost: [Erased] { state.withLock { $0.lost } }
  func setUp() { state.withLock { $0.new = Set(Erased.allCases) } }
  func erase(_ what: Erased) {
    state.withLock { if $0.new.remove(what) != nil { $0.lost.append(what) } }
  }
}

/// The phone as one of the two deletions has it: slow at whichever step the test says.
private final class Slow: ErasingPhone {
  let arrived = Mutex(false)
  let held = Gate()
  private let things: Things
  private let stop: Int?
  private let box: BoxAnswer
  private let steps = Mutex(0)

  init(_ things: Things, at stop: Int?, box: BoxAnswer = .closed) {
    (self.things, self.stop, self.box) = (things, stop, box)
  }

  private func step() async {
    let step = steps.withLock {
      $0 += 1
      return $0
    }
    guard step == stop else { return }
    arrived.withLock { $0 = true }
    await held.wait()
  }

  func erase(_ what: Erased) async -> Bool {
    await step()
    things.erase(what)
    return true
  }
  func names(of what: Erased) async -> [String]? {
    await step()
    return []
  }
  func erase(_ what: Erased, named: [String]) async -> Bool { await erase(what) }
  func lookAgain() async -> Set<Erased> {
    await step()
    Erased.allCases.forEach(things.erase)
    return []
  }
  func deleteBoxes() async -> [String: BoxAnswer]? {
    await step()
    return ["box": box]
  }
  func goOnClosing() async -> [String: BoxAnswer]? { await deleteBoxes() }
}

/// An opening is finishing a deletion that was cut off, iPhone is slow, and the person asks again.
/// The start doesn't wait long for the first, so the second comes while it's at work.
@Suite struct OneDeletionTests {
  /// More than either one takes, so that every step of both is stopped at.
  static let steps = 1...14

  private struct Run {
    let things = Things()
    let shared = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let gates: Gates

    init() throws {
      try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)
      let note = try #require(SavedStore<EraseNote>(.erasing, in: shared))
      #expect(note.write(EraseNote(asked: now, left: Erased.allCases)) == .saved)
      let shared = shared
      gates = Gates { DeleteEverything.isUnfinished(in: shared) }
    }

    func deletion(_ phone: Slow) throws -> DeleteEverything {
      try #require(DeleteEverything(phone: phone, shared: shared))
    }
  }

  private func until(_ isThere: () -> Bool) async {
    while !isThere(), !Task.isCancelled { await Task.yield() }
  }

  @Test(arguments: steps, [nil] + steps.map(Optional.some))
  func whatIsSetUpAfterwardsStays(first: Int, second: Int?) async throws {
    let run = try Run()
    defer { try? FileManager.default.removeItem(at: run.shared) }
    let one = Slow(run.things, at: first)
    // The second is told that another box is still there, which must not be forgotten.
    let two = Slow(run.things, at: second, box: .waiting)
    let oneDeletion = try run.deletion(one)
    let twoDeletion = try run.deletion(two)
    let isOneDone = Mutex(false)
    let isTwoDone = Mutex(false)

    let finishing = Task {
      _ = await run.gates.deleting { await oneDeletion.goOn(at: now) }
      isOneDone.withLock { $0 = true }
    }
    await until { one.arrived.withLock { $0 } || isOneDone.withLock { $0 } }
    // As the start does when it lets the parts go.
    run.gates.shut()
    let asked = Task {
      let result = await run.gates.deleting { await twoDeletion.start(at: now) }
      // The app starts anew, and the person sets up.
      if run.gates.now.isOpen { run.things.setUp() }
      isTwoDone.withLock { $0 = true }
      return result
    }
    await until {
      two.arrived.withLock { $0 } || isTwoDone.withLock { $0 } || run.gates.atWork == 2
    }
    one.held.open()
    await finishing.value
    // While the second is still at work nothing may be written.
    await until { two.arrived.withLock { $0 } || isTwoDone.withLock { $0 } }
    if !isTwoDone.withLock({ $0 }) { #expect(!run.gates.now.isOpen) }
    two.held.open()
    let result = await asked.value

    #expect(run.things.lost == [])
    #expect(run.gates.now.isOpen)
    #expect(result?.left == [.box])
    let note = try #require(SavedStore<EraseNote>(.erasing, in: run.shared))
    #expect(note.read().value?.left == [.box])
  }

  @Test(.timeLimit(.minutes(1)))
  func theSecondOpensAppsWithoutWaitingForTheFirst() async throws {
    let run = try Run()
    defer { try? FileManager.default.removeItem(at: run.shared) }
    let one = Slow(run.things, at: 1)
    let two = Slow(run.things, at: nil)
    let oneDeletion = try run.deletion(one)
    let twoDeletion = try run.deletion(two)
    let areOpen = Mutex(false)

    let finishing = Task { await run.gates.deleting { await oneDeletion.goOn(at: now) } }
    await until { one.arrived.withLock { $0 } }
    let asked = Task {
      await run.gates.deleting(atOnce: { areOpen.withLock { $0 = true } }) {
        await twoDeletion.start(at: now)
      }
    }
    // With the first still held: a second that opened apps only after it would never get here.
    await until { areOpen.withLock { $0 } }
    one.held.open()
    _ = await (finishing.value, asked.value)
  }
}
