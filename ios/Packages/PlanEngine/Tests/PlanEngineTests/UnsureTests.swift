import Foundation
import Promises
import Synchronization
import Testing

@testable import PlanEngine

/// A file with one thing in it that can't be read any more. Taking it as "never said" could offer an
/// earlier night to someone who must never get one.
struct UnsureTests {
  /// What was in the file, after `lost` was cut out of it.
  private static func cut(_ lost: String, from state: State) throws -> State {
    let data = try #require(state.encoded)
    var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    let path = lost.split(separator: ".").map(String.init)
    if path.count == 2, var inner = object[path[0]] as? [String: Any] {
      inner[path[1]] = nil
      object[path[0]] = inner
    } else {
      object[lost] = nil
    }
    return try JSONDecoder().decode(
      State.self, from: JSONSerialization.data(withJSONObject: object))
  }

  /// A phone where an earlier night is offered on day 7.
  private static func offered() async throws -> (World, State) {
    let world = World()
    _ = await world.setUp()
    for night in 0..<7 { world.record(night) }
    #expect(world.planner.offer(at: world.at(7, 10))?.change == .earlier(lock: .init(23, 55)))
    guard case .data(let data) = world.store.read() else { throw PretendTrouble() }
    return (world, try JSONDecoder().decode(State.self, from: data))
  }
  private struct PretendTrouble: Error {}

  private static func opened(_ world: World, _ state: State, lost: Set<String>) -> World {
    World(lock: world.lock, store: FakeStore(.contents(PlanContents(state), lost: lost)))
  }

  @Test(
    arguments: Unsure.allCases.filter {
      ![.typed, .lockTimes, .started, .forgotLast, .forgotAt].contains($0)
    }
    .map(\.rawValue) + ["answers", "waits", "moves"])
  func nothingEarlierIsOfferedOnceItsGone(_ lost: String) async throws {
    let (world, state) = try await Self.offered()
    var again = Self.opened(world, try Self.cut(lost, from: state), lost: [lost])
    let lock = world.lockTime
    // Nor after the file was written without it, and opened again.
    for _ in 0..<3 {
      #expect(again.planner.offer(at: world.at(7, 10)) == nil)
      #expect(again.planner.canRead() && again.lockTime == lock)
      again.planner.calendarTimes(lastEnd: world.at(7, 9), firstStart: nil, at: world.at(7, 10))
      again = World(lock: world.lock, store: again.store)
    }
  }

  /// What can't change who's offered what costs only itself.
  @Test(arguments: ["own", "history", "zone", "event", "answers.coffee", "tonight", "days"])
  func theRestIsNothingToBeCarefulAbout(_ lost: String) async throws {
    let (world, state) = try await Self.offered()
    let again = Self.opened(world, try Self.cut(lost, from: state), lost: [lost])
    #expect(again.planner.healthAnswer() == .clear)
    #expect(again.planner.canRead() && again.planner.writable)
    #expect(again.lockTime == world.lockTime)
    if lost != "days" { #expect(again.planner.offer(at: world.at(7, 10)) != nil) }
  }

  @Test func aLostHealthAnswerIsAskedAgainAndNeverReadsAsNo() async throws {
    let (world, state) = try await Self.offered()
    let again = Self.opened(
      world, try Self.cut("answers.health", from: state), lost: ["answers.health"])
    #expect(again.planner.healthAnswer() == .careful)
    #expect(again.planner.questions(at: world.at(7, 10)).contains(.health))
    await again.tell(.health, "no", at: world.at(7, 10))
    #expect(again.planner.healthAnswer() == .clear)
    #expect(!again.planner.questions(at: world.at(7, 10)).contains(.health))
    #expect(again.planner.offer(at: world.at(7, 10)) != nil)
  }

  /// They may have said yes to lying awake longer. That holds until they say no, and counts as no yes.
  @Test func aLostYesHoldsEarlierNightsBackUntilItsAnswered() async throws {
    let (world, state) = try await Self.offered()
    for answer in ["yes", "no"] {
      let again = Self.opened(
        world, try Self.cut("waits.awake", from: state), lost: ["waits.awake"])
      for night in 7..<35 { world.record(night) }
      for day in [7, 14, 35] { #expect(again.planner.offer(at: world.at(day, 10)) == nil) }
      #expect(again.planner.questions(at: world.at(35, 10)).contains(.awakeLonger))
      #expect(again.planner.healthAnswer() == .clear)
      await again.tell(.awakeLonger, answer, at: world.at(35, 10))
      guard case .data(let data) = again.store.read() else { throw PretendTrouble() }
      let kept = try JSONDecoder().decode(State.self, from: data)
      #expect(kept.answers.awakeStops == nil && !kept.unsure.contains(.awake))
      #expect(kept.waits.awake?.map(\.yes) == [answer == "yes"])
    }
  }

  /// Everything that waits on an answer has a question that ends the wait.
  @Test func answeringAllOfThemAgainEndsIt() async throws {
    let (world, state) = try await Self.offered()
    let again = Self.opened(world, try Self.cut("answers", from: state), lost: ["answers"])
    let asked = again.planner.questions(at: world.at(7, 10))
    #expect(Set(asked).isSuperset(of: Unsure.allCases.compactMap(\.question)))
    for question in asked { await again.tell(question, "no", at: world.at(7, 10)) }
    #expect(again.planner.healthAnswer() == .clear)
    #expect(!again.planner.questions(at: world.at(7, 10)).contains(.under18))
  }

  @Test(arguments: ["typed", "lockTimes"])
  func lostTimesLeaveTheLockWhereItIs(_ lost: String) async throws {
    let world = World()
    _ = await world.setUp()
    let hours = UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6, 20)))
    _ = await world.planner.send(.lockTimes(hours), at: world.at(1, 12))
    guard case .data(let data) = world.store.read() else { throw PretendTrouble() }
    let state = try Self.cut(lost, from: JSONDecoder().decode(State.self, from: data))
    let again = Self.opened(world, state, lost: [lost])
    await again.tell(.coffee, "no", at: world.at(2, 12))
    #expect(again.lockTime == .init(22, 10))
    // What the plan would ask of the lock is what it has.
    guard case .data(let kept) = again.store.read() else { throw PretendTrouble() }
    let now = try JSONDecoder().decode(State.self, from: kept)
    #expect(now.lockTimes == hours && now.unsure.isEmpty)
  }

  /// Nights they asked to be forgotten aren't spoken of because the file forgot that.
  @Test func whatWasForgottenStaysForgotten() async throws {
    let (world, state) = try await Self.offered()
    let again = Self.opened(world, state, lost: ["since", "forgotLast", "forgotAt"])
    #expect(
      again.planner.facts(at: world.at(7, 10)).value(.recentWakeUps, at: world.at(7, 10)) ?? []
        == [])
  }

  /// A full phone: what couldn't be saved is tried again, and isn't lost while the app runs.
  @Test func whatCouldntBeSavedIsTriedAgain() async {
    let store = FullStore()
    let world = World()
    let calendar = world.calendar
    let planner = Planner(store: store, lock: world.lock, calendar: { calendar })
    store.isFull.withLock { $0 = true }
    _ = await planner.send(.told(question: "coffee", answers: ["no"]), at: world.at(0, 12))
    #expect(store.held.withLock { $0 } == nil)
    store.isFull.withLock { $0 = false }
    _ = planner.plan(at: world.at(0, 12))
    #expect(store.held.withLock { $0 }?.state.answers.coffee == .no)
  }

  /// An older copy of the file still has what they want forgotten.
  @Test(arguments: [
    PlanCommand.forgetEverything, .forget(fact: FactKey<HealthAnswer>.healthAnswer.id),
  ])
  func whatsForgottenGoesFromTheCopiesToo(_ command: PlanCommand) async {
    let store = FullStore()
    let world = World()
    let calendar = world.calendar
    let planner = Planner(store: store, lock: world.lock, calendar: { calendar })
    _ = await planner.send(.told(question: "health", answers: ["yes"]), at: world.at(0, 12))
    #expect(store.copiesGone.withLock { $0 } == 0)
    _ = await planner.send(command, at: world.at(0, 12))
    #expect(store.copiesGone.withLock { $0 } == 1)
    #expect(store.held.withLock { $0 }?.state.answers.health == nil)
  }
}

private final class FullStore: PlanStore {
  let copiesGone = Mutex(0)
  let isFull = Mutex(false)
  let held = Mutex<PlanContents?>(nil)
  func read() -> PlanStored { .nothing }
  func write(_ data: Data) {}
  func write(_ contents: PlanContents) -> Bool {
    if isFull.withLock({ $0 }) { return false }
    held.withLock { $0 = contents }
    return true
  }
  func delete() {}
  func deleteCopies() { copiesGone.withLock { $0 += 1 } }
}
