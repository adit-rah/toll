import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import Start

/// An opening on an iPhone that takes its time. The first page is there without it, and stays as it is.
@MainActor @Suite(.serialized) struct FirstPageTests {
  /// What someone sees from the moment the app is opened.
  private final class Seen {
    var pages: [Page] = []
    /// How often everything had been read when the first page was drawn, that reading with it.
    var looksBefore: Int?
    /// The files that its thread had read by then.
    var read: [String]?
  }

  /// Turned over by the host, and drawn on a turn of its own, as SwiftUI does.
  private func drawing(_ someone: Someone) -> Seen {
    let seen = Seen()
    someone.quiet = .milliseconds(600)
    let iPhone = someone.iPhone
    someone.draws = { host in
      iPhone.set { $0.readByPages = [] }
      host.changed = { [weak host] in
        Task { @MainActor in
          guard let host, host.isKnown else { return }
          let now = host.snapshotForPage()
          if seen.looksBefore == nil { seen.looksBefore = host.looks }
          if seen.read == nil { seen.read = iPhone.state.withLock { $0.readByPages } }
          let journey = Journey(Someone.features, at: .tonight, now)
          if let page = journey?.page(now), seen.pages.last != page { seen.pages.append(page) }
        }
      }
    }
    return seen
  }

  /// Closed after an evening, with iPhone's answers known.
  private func closed(_ change: (inout SimPhone.State) -> Void = { _ in }) async -> Someone {
    let before = await Someone.ready("tonight", hour: 20)
    before.iPhone.set { change(&$0) }
    await before.front()
    await before.host.settled()
    let next = Someone(hour: 20, on: before.iPhone.asItIs())
    next.now = before.now
    return next
  }

  @Test func iPhoneIsntWaitedForAndOneLookIsEnough() async {
    let someone = await closed { $0.notificationsAllowed = true }
    let seen = drawing(someone)
    someone.iPhone.set { $0.holdsAnswers = true }
    let opening = Task { await someone.launch() }
    await Someone.until { !seen.pages.isEmpty }
    #expect(!seen.pages.isEmpty)
    #expect(seen.looksBefore == 1)
    let first = seen.pages.first
    // It goes by what iPhone said the last time.
    #expect(someone.host.recentLook().allowed[.notifications] == true)
    someone.iPhone.set { $0.holdsAnswers = false }
    await opening.value
    await someone.host.settled()
    try? await Task.sleep(for: .milliseconds(100))
    #expect(seen.pages.allSatisfy { $0 == first }, "Home changed under them")
  }

  /// The very first time, or with the file gone, there's nothing to go by. A page would ask for what
  /// they've said yes to, so it waits.
  @Test func withNothingToGoByItWaitsForTheAnswers() async {
    let someone = await closed { $0.notificationsAllowed = true }
    try? FileManager.default.removeItem(
      at: someone.iPhone.folder.appendingPathComponent("phone-said.json"))
    let seen = drawing(someone)
    someone.iPhone.set { $0.holdsAnswers = true }
    let opening = Task { await someone.launch() }
    try? await Task.sleep(for: .milliseconds(400))
    #expect(seen.pages.isEmpty)
    someone.iPhone.set { $0.holdsAnswers = false }
    await Someone.until { !seen.pages.isEmpty }
    #expect(someone.host.recentLook().allowed[.notifications] == true)
    await opening.value
  }

  /// Turned off in Settings since: the page hears it once iPhone has said so.
  @Test func anAnswerThatChangedStillComesIn() async {
    let someone = await closed { $0.notificationsAllowed = true }
    let seen = drawing(someone)
    someone.iPhone.set { ($0.holdsAnswers, $0.notificationsAllowed) = (true, false) }
    let opening = Task { await someone.launch() }
    await Someone.until { !seen.pages.isEmpty }
    #expect(someone.host.recentLook().allowed[.notifications] == true)
    someone.iPhone.set { $0.holdsAnswers = false }
    await opening.value
    #expect(someone.host.recentLook().allowed[.notifications] == false)
  }

  /// The disk is stuck when they answer one of iPhone's questions.
  @Test func anAnswerDoesntWaitForTheDisk() async {
    let someone = await closed { $0.notificationsAllowed = true }
    await someone.launch()
    await someone.host.settled()
    someone.iPhone.set { $0.refuses = true }
    someone.iPhone.startCounting()
    someone.iPhone.stick(.save)
    let began = ContinuousClock.now
    _ = await someone.host.carryOut(.ask(.notifications))
    let took = ContinuousClock.now - began
    #expect(someone.host.recentLook().allowed[.notifications] == false)
    #expect(took < .seconds(2))
    someone.iPhone.stick()
    await someone.host.settled()
    guard case .value(let said) = someone.start.said?.read() else {
      Issue.record("Nothing was kept")
      return
    }
    #expect(said.answers[.notifications] == false)
  }

  /// It was known when the app was closed, so nothing says that all is well first.
  @Test func aLockThatIsOffIsOnTheFirstPage() async {
    let someone = await closed { $0.allows = false }
    let seen = drawing(someone)
    someone.iPhone.set { $0.holdsAnswers = true }
    let opening = Task { await someone.launch() }
    await Someone.until { !seen.pages.isEmpty }
    let words = seen.pages.first?.shown.joined(separator: " ") ?? ""
    #expect(someone.host.recentLook().lock.state == .broken(.accessOff))
    #expect(words.contains("Locking is off") || words.contains("access"), "\(words)")
    someone.iPhone.set { $0.holdsAnswers = false }
    await opening.value
    #expect(seen.pages.allSatisfy { $0 == seen.pages.first })
  }

  /// The parts' files are read before the page is drawn, so that its thread waits for no disk.
  @Test func thePageReadsNoFile() async {
    let someone = await closed()
    let seen = drawing(someone)
    await someone.launch()
    await Someone.until { !seen.pages.isEmpty }
    #expect(seen.read == [])
  }
}
