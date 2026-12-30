import Foundation
import Pages
import Promises
import StageRules
import Synchronization
import Testing

@testable import Start

/// Every file is read once before the first page. One of them is no good.
@MainActor @Suite(.serialized) struct FilesAheadBreakerTests {
  private final class Seen { var pages: [Page] = [] }

  private func drawing(_ someone: Someone) -> Seen {
    let seen = Seen()
    someone.quiet = .milliseconds(600)
    someone.draws = { host in
      host.changed = { [weak host] in
        Task { @MainActor in
          guard let host, host.isKnown else { return }
          let now = host.snapshotForPage()
          let page = Journey(Someone.features, at: .tonight, now)?.page(now)
          if let page, seen.pages.last != page { seen.pages.append(page) }
        }
      }
    }
    return seen
  }

  /// Someone who has used most of it, with the app closed.
  private func used() async -> Someone {
    let before = await Someone.ready("tonight", hour: 20)
    before.iPhone.set { $0.notificationsAllowed = true }
    _ = await before.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await before.front()
    await before.host.settled()
    await before.host.leave()
    await before.host.settled()
    return before
  }

  private func names(_ iPhone: SimPhone) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: iPhone.folder.path)) ?? [])
      .filter { $0.hasSuffix(".json") }.sorted()
  }

  private func all(_ iPhone: SimPhone) -> [String: Data] {
    let found = FileManager.default.enumerator(at: iPhone.folder, includingPropertiesForKeys: nil)
    var all: [String: Data] = [:]
    while let url = found?.nextObject() as? URL {
      all[url.lastPathComponent] = try? Data(contentsOf: url)
    }
    return all
  }

  private func opened(
    _ before: Someone, _ change: (SimPhone) throws -> Void
  ) async rethrows -> (Someone, Seen) {
    let someone = Someone(on: before.iPhone.asItIs())
    someone.now = before.now
    try change(someone.iPhone)
    let seen = drawing(someone)
    await someone.launch()
    await someone.host.settled()
    return (someone, seen)
  }

  /// Broken, cut off, or from a newer version: the page comes, and what was there is still there.
  @Test(arguments: ["broken", "half", "newer"])
  func aFileThatCantBeReadStopsNothingAndStays(_ how: String) async throws {
    let before = await used()
    let names = names(before.iPhone)
    #expect(names.count > 5, "\(names)")
    for name in names {
      var bad = Data()
      let (someone, seen) = try await opened(before) { iPhone in
        let url = iPhone.folder.appendingPathComponent(name)
        let whole = try Data(contentsOf: url)
        let words = String(decoding: whole, as: UTF8.self)
        switch how {
        case "broken": bad = Data("{\"schema\": 1, \"value\": 7}".utf8)
        case "half": bad = whole.prefix(whole.count / 2)
        default:
          bad = Data(
            words.replacingOccurrences(
              of: "\"schema\"\\s*:\\s*\\d+", with: "\"schema\":99", options: .regularExpression
            ).utf8)
        }
        try bad.write(to: url)
      }
      let kept = all(someone.iPhone).filter { $0.value == bad }.map(\.key).sorted()
      #expect(!kept.isEmpty, "\(how) \(name): what was in it is gone")
      if how == "newer" { #expect(kept.contains(name), "\(name) was written over") }
      #expect(!seen.pages.isEmpty || !someone.host.isKnown, "\(how) \(name): no page")
    }
  }

  /// Just after a restart the files are shut, and then they open. All is as they left it.
  @Test func filesThatAreShutAreReadLater() async {
    let before = await used()
    let was = all(before.iPhone)
    let someone = Someone(on: before.iPhone.asItIs())
    someone.now = before.now
    someone.iPhone.set { $0.isFolderSealed = true }
    _ = drawing(someone)
    let opening = Task { await someone.launch() }
    try? await Task.sleep(for: .seconds(2))
    let shut = all(someone.iPhone)
    #expect(shut == was, "\(shut.filter { was[$0.key] != $0.value }.keys)")
    someone.iPhone.set { $0.isFolderSealed = false }
    await opening.value
    await someone.front()
    await someone.host.settled()
    let (now, then) = (someone.host.snapshot(), before.host.snapshot())
    #expect(someone.host.isKnown)
    #expect(now.rules == then.rules && now.usual == then.usual)
    #expect(someone.pageID == .tonight, "Setup is begun again")
  }

  /// The disk doesn't answer for one of them. Nobody waits for one that no page needs.
  @Test func aFileThatNeverAnswersHoldsNothingUp() async {
    let before = await used()
    for name in ["messages.json", "phone-said.json"] {
      let someone = Someone(on: before.iPhone.asItIs())
      someone.now = before.now
      let iPhone = someone.iPhone
      iPhone.set { $0.stuckFile = name }
      let seen = drawing(someone)
      DispatchQueue.global().asyncAfter(deadline: .now() + 4) { iPhone.set { $0.stuckFile = nil } }
      let began = ContinuousClock.now
      let opening = Task { await someone.launch() }
      while seen.pages.isEmpty, ContinuousClock.now - began < .seconds(12) {
        try? await Task.sleep(for: .milliseconds(5))
      }
      let took = ContinuousClock.now - began
      #expect(took < .seconds(3.5), "\(name)")
      await opening.value
      await someone.host.settled()
      #expect(someone.host.snapshot().rules.unlocksAWeek == 5, "\(name)")
    }
  }
}

/// The disk doesn't answer for what was asked of the lock. The first opening after an update reads that file
/// earlier than any other does, and is no worse for it.
@MainActor @Suite(.serialized) struct StuckAskedTests {
  private func opened(_ before: Someone, _ openedBefore: String) -> (Someone, Task<Void, Never>) {
    before.start.asked?.write(
      LockAsked(
        [.init(.setRules(NightRules(unlocksAWeek: 5)), at: before.now)], openedBy: openedBefore))
    let someone = Someone(on: before.iPhone.asItIs())
    someone.now = before.now
    someone.quiet = .milliseconds(600)
    someone.iPhone.set { ($0.openedBefore, $0.stuckFile) = (openedBefore, "asked.json") }
    return (someone, Task { await someone.launch() })
  }

  /// Longer than anyone waits for one step of a start.
  @Test(arguments: ["2", "1"]) func whatWasAskedIsDoneOnceItAnswers(_ openedBefore: String) async {
    let (someone, opening) = opened(await Someone.ready("tonight", hour: 20), openedBefore)
    try? await Task.sleep(for: .seconds(5))
    someone.iPhone.set { $0.stuckFile = nil }
    await opening.value
    await someone.host.settled()
    #expect(someone.host.isKnown)
    #expect(someone.host.snapshot().rules.unlocksAWeek == 5)
  }

  @Test(arguments: ["2", "1"]) func theWayOutWaitsForNoFile(_ openedBefore: String) async {
    let before = await Someone.ready("tonight", hour: 20)
    _ = await before.host.carryOut(.send(.lock(.lockNow(from: .app))))
    await before.host.settled()
    #expect(before.iPhone.isShut)
    let (someone, opening) = opened(before, openedBefore)
    try? await Task.sleep(for: .seconds(1))
    let began = ContinuousClock.now
    _ = await someone.host.carryOut(.send(.lock(.unlock(.urgent))))
    #expect(ContinuousClock.now - began < .seconds(3))
    #expect(!someone.iPhone.isShut, "Apps are still shut")
    someone.iPhone.set { $0.stuckFile = nil }
    await opening.value
    await someone.host.settled()
    #expect(someone.host.isKnown)
    #expect(!someone.iPhone.isShut)
  }
}
