import Foundation
import Promises
import Testing

@testable import Start

// Timed: it waits in real seconds for work that ends by itself.

/// What the lock or iPhone says long after it was asked, or doesn't say any more.
@MainActor @Suite(.serialized) struct HeardLateTests {
  /// There's nothing to undo, and the lock is stuck. A minute and a half later it says no: they're told
  /// then, for a minute from then on.
  @Test func aLateNoIsSaidWhenItComes() async {
    let someone = await Someone.ready("tonight", hour: 20)
    let host: AppHost = someone.host
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    let tap = Task { _ = await host.carryOut(.send(.lock(.undo(from: .app)))) }
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    someone.iPhone.set { $0.ticks += 90 }
    someone.now += 90
    someone.iPhone.stick()
    await tap.value
    await host.settled()
    #expect(host.snapshot().refusalSaid != nil, "Nobody said that it wasn't done")
    someone.now += 61
    #expect(host.snapshot().refusalSaid == nil)
  }

  private func closed(_ change: (inout PhoneSaid) -> Void) async -> Someone {
    let before = await Someone.ready("tonight", hour: 20)
    var said = PhoneSaid()
    change(&said)
    #expect(before.start.said?.write(said) == .saved)
    let next = Someone(on: before.iPhone.asItIs())
    next.now = before.now
    return next
  }

  /// iPhone has forgotten what they said about Screen Time, and is asked twice as the app opens.
  @Test func aForgottenYesToScreenTimeIsOver() async {
    let someone = await closed { $0.allowed = ["screenTime": true, "notifications": true] }
    someone.iPhone.set { $0.holdsAnswers = true }
    let opening = Task { await someone.launch() }
    await Someone.until { someone.host?.isKnown == true }
    #expect(someone.host.snapshot().allowed[.screenTime] == true)
    let again = Task { await someone.host.refresh() }
    try? await Task.sleep(for: .milliseconds(100))
    someone.iPhone.set { $0.holdsAnswers = false }
    await opening.value
    await again.value
    await someone.host.settled()
    #expect(someone.host.snapshot().allowed[.screenTime] == nil)
    #expect(someone.host.snapshot().allowed[.notifications] == nil)
  }

  /// They said yes in this run. iPhone not saying so when it's asked again doesn't take that back.
  @Test func anAnswerGivenHereStaysWhenIPhoneSaysNothing() async {
    let someone = await closed { _ in }
    await someone.launch()
    _ = await someone.host.carryOut(.ask(.screenTime))
    await someone.front()
    await someone.host.settled()
    #expect(someone.host.snapshot().allowed[.screenTime] == true)
  }
}
