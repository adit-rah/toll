import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import Start

// Timed: it waits in real seconds for work that ends by itself.

/// The first page goes by what iPhone said the last time. A lot may have changed since.
@MainActor @Suite(.serialized) struct OldAnswersBreakerTests {
  /// One page, and what it was drawn from.
  private struct Look: Equatable {
    let page: Page
    let state: LockState
    let outlook: LockOutlook
    let allowed: [SystemQuestion: Bool]
  }
  private final class Seen { var looks: [Look] = [] }

  private static func look(_ host: AppHost) -> Look? {
    let now = host.snapshotForPage()
    guard let page = Journey(Someone.features, at: .tonight, now)?.page(now) else { return nil }
    return Look(page: page, state: now.lock.state, outlook: now.lock.outlook, allowed: now.allowed)
  }

  private static func drawing(_ someone: Someone) -> Seen {
    let seen = Seen()
    someone.quiet = .milliseconds(600)
    someone.draws = { host in
      host.changed = { [weak host] in
        Task { @MainActor in
          guard let host, host.isKnown, let look = look(host), seen.looks.last != look else {
            return
          }
          seen.looks.append(look)
        }
      }
    }
    return seen
  }

  enum Since: String, CaseIterable {
    case nothing, accessLost, accessGivenBack, noTimers, notesOff, notesOn, notesNeverAsked
    case healthNeverAsked, aDay, aMonth, anotherZone, anUpdate, restarted
  }
  enum File: String, CaseIterable { case asItWas, missing, damaged, half, newer, allYes, allNo }

  private static func change(_ someone: Someone, _ since: Since) {
    let iPhone = someone.iPhone
    switch since {
    case .nothing: break
    case .accessLost: iPhone.takeAwayScreenTime()
    case .accessGivenBack: iPhone.set { $0.allows = true }
    case .noTimers: iPhone.set { ($0.takesNoTimer, $0.timers) = (true, [:]) }
    case .notesOff: iPhone.set { $0.notificationsAllowed = false }
    case .notesOn: iPhone.set { $0.notificationsAllowed = true }
    case .notesNeverAsked: iPhone.set { $0.notificationsAllowed = nil }
    case .healthNeverAsked: iPhone.set { $0.askedSleep = false }
    case .aDay: someone.wait(until: someone.now + 86_400)
    case .aMonth: someone.wait(until: someone.now + 30 * 86_400)
    case .anotherZone: iPhone.set { $0.zone = "Asia/Tokyo" }
    case .anUpdate: iPhone.set { $0.openedBefore = "1" }
    case .restarted: iPhone.set { $0.ticks = 60 }
    }
  }

  private static func change(_ folder: URL, _ file: File) throws {
    let url = folder.appendingPathComponent("phone-said.json")
    switch file {
    case .asItWas: break
    case .missing: try FileManager.default.removeItem(at: url)
    case .damaged: try Data("{\"schema\": 1, \"value\": 7}".utf8).write(to: url)
    case .half:
      let all = try Data(contentsOf: url)
      try all.prefix(all.count / 2).write(to: url)
    case .newer:
      let all = try String(contentsOf: url, encoding: .utf8)
      let newer = all.replacingOccurrences(
        of: "\"schema\"\\s*:\\s*\\d+", with: "\"schema\":99", options: .regularExpression)
      #expect(newer != all, "\(all)")
      try newer.write(to: url, atomically: true, encoding: .utf8)
    case .allYes, .allNo:
      let all = try String(contentsOf: url, encoding: .utf8)
      let (from, to) = file == .allYes ? ("false", "true") : ("true", "false")
      try all.replacingOccurrences(of: ": \(from)", with: ": \(to)")
        .replacingOccurrences(of: ":\(from)", with: ":\(to)")
        .write(to: url, atomically: true, encoding: .utf8)
    }
  }

  private func closed(_ since: Since) async -> Someone {
    let before = await Someone.ready("tonight", hour: 20)
    before.iPhone.set { $0.notificationsAllowed = since == .notesOn ? false : true }
    if since == .accessGivenBack { before.iPhone.takeAwayScreenTime() }
    await before.front()
    await before.host.settled()
    let next = Someone(hour: 20, on: before.iPhone.asItIs())
    next.now = before.now
    // It's closed: only the lock's timers go on.
    await next.launch()
    await next.host.settled()
    Self.change(next, since)
    return next
  }

  /// What the lock does tonight is on the first page as it is. When iPhone's answers are in, the page is
  /// the one of an opening that knew nothing and waited for them.
  @Test(arguments: Since.allCases, [false, true])
  func theFirstPageIsTrueWhateverChanged(_ since: Since, _ isNight: Bool) async throws {
    try await compare(since, .asItWas, isNight: isNight)
  }

  @Test(arguments: File.allCases, [Since.nothing, .accessLost, .notesOff])
  func theFirstPageIsTrueWhateverTheFileSays(_ file: File, _ since: Since) async throws {
    try await compare(since, file)
  }

  private func compare(_ since: Since, _ file: File, isNight: Bool = false) async throws {
    let old = await closed(since)
    // Well into the lock, which came while the app was closed.
    if isNight { old.wait(until: old.now + 5 * 3600) }
    let told = Someone(on: old.iPhone.asItIs())
    told.now = old.now
    try? FileManager.default.removeItem(
      at: told.iPhone.folder.appendingPathComponent("phone-said.json"))
    told.quiet = .milliseconds(600)
    await told.launch()
    await told.host.settled()
    let right = try #require(Self.look(told.host))

    let someone = Someone(on: old.iPhone.asItIs())
    someone.now = old.now
    try Self.change(someone.iPhone.folder, file)
    let seen = Self.drawing(someone)
    someone.iPhone.set { $0.holdsAnswers = true }
    let waits = [File.missing, .damaged, .half, .newer].contains(file)
    let opening = Task { await someone.launch() }
    // On a busy computer the opening may not even have begun by then.
    if !waits { await Someone.until { !seen.looks.isEmpty } }
    try? await Task.sleep(for: .milliseconds(700))
    let early = seen.looks.count
    someone.iPhone.set { $0.holdsAnswers = false }
    await opening.value
    await someone.host.settled()
    try? await Task.sleep(for: .milliseconds(100))
    let first = try #require(seen.looks.first)
    #expect(first.state == right.state, "\(since) \(file): the first page is wrong about the lock")
    #expect(first.outlook == right.outlook)
    let last = try #require(Self.look(someone.host))
    #expect(last.page == right.page, "\(since) \(file)")
    #expect(last.state == right.state)
    for question in PhoneSaid.questions {
      #expect(
        last.allowed[question] == right.allowed[question],
        "\(since) \(file): \(question) is still what it was once iPhone has answered")
    }
    #expect(seen.looks.allSatisfy { $0.page == first.page }, "\(since) \(file): Home moved")
    #expect((early == 0) == waits, "\(since) \(file): \(early) pages before the answers")
  }

  /// iPhone hasn't been asked about notifications any more, as after a reset of what apps may do. The app
  /// reads everything twice as it opens: when it's made, and when it's in front.
  /// Whichever reading is the last to hear from iPhone.
  @Test(arguments: 0..<8)
  func whatWasResetIsAskedForAgain(_ later: Int) async {
    let old = await closed(.notesNeverAsked)
    let someone = Someone(on: old.iPhone.asItIs())
    someone.now = old.now
    let seen = Self.drawing(someone)
    someone.iPhone.set { $0.holdsAnswers = true }
    let opening = Task { await someone.launch() }
    await Someone.until { !seen.looks.isEmpty }
    try? await Task.sleep(for: .milliseconds(later))
    let again = Task { if later > 0 { await someone.host.refresh() } }
    try? await Task.sleep(for: .milliseconds(200))
    someone.iPhone.set { $0.holdsAnswers = false }
    await opening.value
    await again.value
    await someone.host.settled()
    #expect(someone.host.snapshot().allowed[.notifications] == nil)
  }

  /// Screen Time takes its time too, so the lock hasn't had its look. Nothing says it will lock.
  @Test func aSlowScreenTimeIsntTakenForYes() async throws {
    let old = await closed(.accessLost)
    let someone = Someone(on: old.iPhone.asItIs())
    someone.now = old.now
    let seen = Self.drawing(someone)
    someone.iPhone.set { $0.holdsAnswers = true }
    someone.iPhone.stick(.screenTime)
    let opening = Task { await someone.launch() }
    try? await Task.sleep(for: .seconds(5))
    #expect(seen.looks.allSatisfy { !$0.outlook.willLock }, "\(seen.looks.map(\.state))")
    someone.iPhone.stick()
    someone.iPhone.set { $0.holdsAnswers = false }
    await opening.value
    await someone.host.settled()
    #expect(seen.looks.allSatisfy { !$0.outlook.willLock }, "\(seen.looks.map(\.state))")
    #expect(try #require(Self.look(someone.host)).state == .broken(.accessOff))
  }
}
