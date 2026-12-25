import Foundation
import PostOffice
import Promises
import Testing

@testable import SavedFiles

/// Two iPhones with one iCloud Keychain: using Friends, deleting everything and opening the app, in any
/// order, offline or not, and stopped anywhere. The same seeds every time.
struct TwoIPhonesTests {
  /// `PEOPLE` is how many runs, as in the other packages. The nightly run does 1,000.
  static let runs = Int(ProcessInfo.processInfo.environment["PEOPLE"] ?? "") ?? 150
  /// The runs that meet the rare fault below. A seed is added only when its steps are that fault's.
  static let known: Set<Int> = [455]

  /// Whoever last chose to use Friends keeps the box until they delete it or the other iPhone takes it,
  /// and "done" is only said once the boxes there were are gone.
  @Test func anyOrderKeepsTheNewestWish() async throws {
    for seed in 0..<Self.runs {
      if Self.known.contains(seed) {
        await withKnownIssue("a move whose answer was lost") { try await run(seed) }
      } else {
        try await run(seed)
      }
    }
  }

  /// The rare fault, on its own. A move reaches the server and its answer doesn't reach the iPhone. The
  /// other iPhone, asked to use Friends, still thinks it has the box, so it doesn't ask the server.
  /// Deleting everything on the first then closes the box the second is using.
  @Test func aMoveWhoseAnswerWasLostThenDeleted() async throws {
    // Stopped after each step in turn, so that one of them is the server's answer.
    var steps = 0
    var closed: [Int] = []
    var wasKilled = true
    while wasKilled {
      steps += 1
      let one = RealPhone(BoxServer(), MemorySafe())
      let two = RealPhone(one.server, one.iCloud)
      let used = try await two.use()
      _ = try? await one.use(steps)
      wasKilled = one.life.isOver
      guard wasKilled else { break }
      _ = try await two.use()
      _ = await one.start()
      if !one.server.boxes.contains(used.number) { closed.append(steps) }
    }
    #expect(steps > 3)
    withKnownIssue("a move whose answer was lost") {
      #expect(closed.isEmpty, "stopped after \(closed)")
    }
  }

  private func run(_ seed: Int) async throws {
    var dice = Dice(state: UInt64(seed) &* 0x9E37_79B9_7F4A_7C15 | 1)
    let one = RealPhone(BoxServer(), MemorySafe())
    let phones = [one, RealPhone(one.server, one.iCloud)]
    var user: (phone: Int, box: String)?
    // The boxes there were when each iPhone was last told to delete everything.
    var asked: [Set<String>] = [[], []]
    var isCertain = [true, true]
    var story = "seed \(seed):"
    for _ in 0..<14 {
      let which = Int(dice.next() % 2)
      let phone = phones[which]
      let steps = dice.next() % 3 == 0 ? Int(dice.next() % 24) + 1 : nil
      let isOnline = dice.next() % 4 != 0
      one.server.connect(isOnline)
      let what = ["use", "use", "delete", "goOn", "read"][Int(dice.next() % 5)]
      // "0use4-" is the first iPhone, stopped after 4 steps, offline.
      story += " \(which)\(what)\(steps.map(String.init) ?? "")\(isOnline ? "" : "-")"
      switch what {
      case "use":
        // Every launch goes on with deleting first, and nothing is set up until it lets it.
        let left = await phone.goOn()
        guard left?.canStartAgain != false else { continue }
        if let box = try? await phone.use(steps) {
          user = (which, box.number)
          asked[which] = []
          isCertain[which] = true
        } else if user?.phone != which {
          // It may have got as far as the server, and then neither knows.
          user = nil
          isCertain[which] = false
        }
      case "read":
        _ = await phone.goOn()
        phone.life.start(dyingAfter: steps)
        _ = try? await phone.post().read(friends: [])
      default:
        if what == "delete" {
          asked[which] = one.server.boxes
          if user?.phone == which { user = nil }
        }
        let result = what == "delete" ? await phone.start(steps) : await phone.goOn(steps)
        if result?.isDone == true, !phone.life.isOver {
          #expect(one.server.boxes.isDisjoint(with: asked[which]), "\(story)")
        }
      }
      if let user { #expect(one.server.boxes.contains(user.box), "\(story)") }
    }
    one.server.connect(true)
    guard let user, isCertain[1 - user.phone] else { return }
    phones[user.phone].life.start(dyingAfter: nil)
    _ = try? await phones[user.phone].post().read(friends: [])
    #expect(try await phones[user.phone].post().friendsHere() == .here, "\(story)")
  }
}

extension RealPhone {
  fileprivate func start(_ steps: Int? = nil) async -> EraseResult? {
    await open(steps) { await $0.start(at: DeleteTests.now) }
  }
  fileprivate func goOn(_ steps: Int? = nil) async -> EraseResult? {
    await open(steps) { await $0.goOn(at: DeleteTests.now) }
  }
  fileprivate func use(_ steps: Int? = nil) async throws -> BoxAddress {
    life.start(dyingAfter: steps)
    return try await post().openBox(deliverTo: nil, after: .startFresh)
  }
}

private struct Dice {
  var state: UInt64
  mutating func next() -> UInt64 {
    state ^= state << 13
    state ^= state >> 7
    state ^= state << 17
    return state >> 11
  }
}
