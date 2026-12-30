import Foundation
import Pages
import Promises

/// One command, to whichever part takes it.
extension AppHost {
  /// The chosen apps, to the lock. False when it didn't take them, so that no page says it did.
  func hand(_ apps: AppChoice, for id: UUID? = nil) async -> Bool {
    guard started.lock != nil else { return false }
    refusal = nil
    return await send(.lock(.choose(apps, for: id))) && refusal == nil
  }

  func answer(_ question: SystemQuestion) async -> Bool? {
    for part in keepers {
      if let answer = await part.ask(question) { return answer }
    }
    return await phone.ask(question)
  }

  var isLocked: Bool? { started.lock?.status(at: clock()).isLocked }

  /// False when no part takes it.
  func send(_ command: AppCommand) async -> Bool {
    // Before and after: a page drawn while the lock is at it mustn't keep an old answer.
    asked = nil
    lastLook = nil
    defer {
      asked = nil
      lastLook = nil
    }
    let now = clock()
    for part in keepers {
      guard let answer = await part.carryOut(command, at: now) else { continue }
      if case .refused(let why) = answer, let state = started.lock?.status(at: now).state {
        refusal = RefusalSaid(why: why, state: state, asked: now, at: clock())
      }
      if answer == .deletionRead {
        await starter.deletionRead(at: now)
        started.deletion = nil
      }
      await started.messages?.messages.heard(command, at: now)
      return true
    }
    var taken = true
    switch command {
    // Only the start may delete: it lets go of every part first.
    case .lock(.deleteEverything):
      // Before the files go, so that nothing writes one again.
      await forgetAll()
      started = await starter.deleteEverything(at: now, in: calendar())
      // A page that was drawn meanwhile may have had them read it all again.
      await forgetAll()
      return true
    // With no lock to ask, or one that doesn't answer, the way out is still there.
    case .lock(let command) where command.goesFirst:
      let answer = await wayOut(command, at: now) { [started] in started.lock }
      if case .refused(let why, let status) = answer {
        refusal = RefusalSaid(why: why, state: status.state, asked: now, at: clock())
      }
    case .lock(let command):
      let answer = await started.lock?.send(command, at: now)
      if case .refused(let why, let status) = answer {
        refusal = RefusalSaid(
          why: why, state: status.state, asked: now, at: clock(),
          setting: command.canFollow ? command : nil)
      } else if refusal?.setting?.isAboutTheSame(as: command) == true {
        refusal = nil
      }
    case .plan(let command):
      // Either may take the calendar's week with it.
      if command == .startOver || command == .forgetEverything {
        (toldWeek, toldTimes) = (nil, nil)
      }
      if case .notApplied(let why) = await started.plan?.send(command, at: now),
        let state = started.lock?.status(at: now).state
      {
        refusal = RefusalSaid(why: why, state: state, asked: now, at: clock())
        // The page that asked is told, so it doesn't close as if it were done.
        if command.endsTheirTimes { taken = false }
      }
    // Whoever sends a gift is told whether it's kept to go: only then is what was paid for given.
    case .friends(let command):
      taken = await started.friends?.friends.send(command, at: now) ?? false
    // Only messages take an answer, and they hear every command below.
    case .answer: break
    // Without messages there's nowhere to write it, and the switch must not move.
    case .turn: taken = started.messages != nil
    case .open(let page): toOpen = page
    // "Try again" on a page: everything is read again.
    case .own(let asked) where asked == Self.tryAgain:
      await readAgain()
      await refresh()
    case .own(let asked)
    where asked == Self.heard && (trouble != nil || started.lostSomething):
      if started.lostSomething {
        started.lostSomething = false
        await starter.sawLost()
      }
      await trouble?.heard(at: now)
    case .own, .window, .evening: taken = false
    }
    // After it's carried out, so that nothing someone asked for waits on this.
    await started.messages?.messages.heard(command, at: now)
    return taken
  }

  private func forgetAll() async {
    (toldWeek, toldTimes, phoneSaid) = (nil, nil, nil)
    for keeper in keepers {
      _ = await soon(Task { await keeper.forget() }, within: forgetPatience)
    }
  }
}

extension PlanCommand {
  /// Ending shifts or Ramadan, which puts the lock's old hours back first.
  fileprivate var endsTheirTimes: Bool {
    self == .set(.shifts, false) || self == .set(.ramadan, false)
  }
}
