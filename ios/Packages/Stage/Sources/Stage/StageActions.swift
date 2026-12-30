#if canImport(SwiftUI)
  import Foundation
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// What a tap does, how one page gives way to the next, and what a finger drags.
  extension StageView {
    /// `drawn` is the page it was sent from, when a page sent it.
    func send(_ input: PageInput, from drawn: PageID? = nil) {
      if input != .leftAlone { touches += 1 }
      // The finger that drags the page away came down on a button, and didn't mean it.
      if draggingBack, input.isTouch { return }
      // A page on its way out can't speak for the one that has taken its place.
      if (drawn ?? pageID) != pageID || (input.isTouch && !finger.means(input)) {
        if finger.repeats == nil { host.saw(.ignored(input, on: drawn ?? pageID)) }
        return
      }
      if input.isTouch { finger.tapped(input, at: Self.seconds) }
      // Read now, not when the page was drawn.
      let fresh = host.snapshot()
      guard let before = page, var tapped = journey else { return }
      let steps = tapped.tap(input, fresh, drawn: now)
      guard let token = underway.start(input, steps, at: ContinuousClock.now) else {
        // Its button says that it's still at it.
        atWork = underway.atWork
        host.saw(.ignored(input, on: pageID))
        return
      }
      if steps.isOnce { showWork() }
      host.saw(.input(input, on: before.id))
      let after = tapped.page(fresh)
      var held = between
      held.tapped(before, input, steps, newest: after, token: token)
      let shown = held.page(after)
      let turnedOnly = before.turned(by: input, newest: { after })
      if turnedOnly != before, input.isFelt { felt.feel(atNight: light.isNight) }
      let change = {
        (journey, between) = (tapped, held)
        if !held.holds { refresh(fresh) }
      }
      // What's typed or spun is there already. Only what it brings with it moves.
      if input.isTouch || shown.map({ Movement.rearranges(before, $0) }) == true {
        rearrange(shown == turnedOnly ? StageNumbers.turns : StageNumbers.rearranges, change)
      } else {
        change()
      }
      if held.holds, shown != before { turned += 1 }
      turnOver(from: before)
      Task {
        var mine = turn
        let first = turn
        for part in Walk.parts(of: steps) {
          let step = steps[part.lowerBound]
          // Someone has gone elsewhere since. A late step mustn't pull them back.
          if step.onlyShows, turn != mine { continue }
          switch step {
          case .go, .back, .close:
            run(step)
            mine = turn
          case .fade: run(step)
          case .send, .ask, .chooseApps, .call, .text, .openLink, .share, .listen, .stopListening:
            let answers = await WaysOut.carryOut(steps, part) { now in
              if case .send = step { return await host.carryOut(together: now) }
              return await host.carryOut(step).map { [$0] } ?? []
            }
            for answer in answers where turn == mine { send(answer) }
          }
        }
        underway.finish(token)
        atWork.formIntersection(underway.atWork)
        if turn == first {
          answer(token, steps.allSatisfy(\.onlyShows) ? fresh : nil)
        } else {
          // A page that has turned was drawn from how things stand by then.
          between.answered(token)
        }
        guard voiceOver else { return }
        // A new page is only on show a moment after its step.
        try? await Task.sleep(for: .seconds(StageNumbers.settles))
        if let page, let words = Reading.atOnce(page, after: input, steps) {
          var said = AttributedString(words)
          said.accessibilitySpeechAnnouncementPriority = .high
          AccessibilityNotification.Announcement(said).post()
        }
      }
    }

    /// What the tap asked for is done or refused, and the page shows how things stand, whole.
    private func answer(_ token: Int, _ read: Snapshot?) {
      let shown = page
      caughtUp = host.revision
      let stands = read ?? host.snapshot()
      rearrange {
        if between.answered(token, newest: journey?.page(stands)) {
          felt.feel(isRefusal: true, atNight: light.isNight)
        }
        refresh(stands)
      }
      turnOver(from: shown)
    }

    /// What takes longer than a moment says so on its button.
    private func showWork() {
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.atWorkShows))
        rearrange { atWork = underway.atWork }
      }
    }

    func turnOver(from before: Page?) {
      guard let before, let page, Movement.startsOver(before, page) else { return }
      turnedOver += 1
      finger.turnedThePage()
    }

    /// The clock a finger's touch is timed by.
    static var seconds: Double { ProcessInfo.processInfo.systemUptime }

    private func run(_ step: PageStep) {
      switch step {
      case .go(let page):
        let read = readForTurning()
        move(MoveCause(tab: journey?.tab), read: read) { $0.go(page, read) }
      case .back: leave(read: readForTurning())
      case .close:
        stopHearing()
        move(MoveCause(tab: journey?.tab), back: true, read: readForTurning()) { $0.close() }
      // Black over a page would leave VoiceOver reading what nobody can see.
      case .fade:
        if !voiceOver { withAnimation(.easeInOut(duration: StageNumbers.fade)) { faded = true } }
      case .send, .ask, .chooseApps, .call, .text, .openLink, .share, .listen, .stopListening: break
      }
    }

    /// The same page holds other things now, such as Tonight as it locks.
    func controlsSlid(from before: Controls?, to after: Controls?) {
      guard let before, let after else { return }
      finger.slid(after.changed(since: before), at: Self.seconds)
    }

    /// A page left while the microphone is on turns it off.
    private func stopHearing() {
      let listening = page?.parts.contains { if case .listening = $0 { true } else { false } }
      guard listening == true else { return }
      Task { _ = await host.carryOut(.stopListening) }
    }

    /// Told here and not where it's tapped: there may be nothing under it on the new page.
    func cameDown(_ point: CGPoint, at now: Double) {
      finger.cameDown(x: point.x, y: point.y, at: now)
      if let again = finger.repeats { host.saw(.ignored(again, on: pageID)) }
    }

    /// The arrow or the close, however it was reached.
    func takeWayOut() {
      guard finger.means(Finger.wayOut) else { return }
      finger.tapped(Finger.wayOut, at: Self.seconds)
      host.saw(.wayOut)
      leave()
    }

    /// How things stand after what the tap asked for. The next page is drawn from it, and the one that
    /// goes isn't drawn again first.
    private func readForTurning() -> Snapshot {
      caughtUp = host.revision
      let fresh = host.snapshot()
      // These have a movement of their own.
      if fresh.lock.isLocked != now.lock.isLocked || fresh.lock.isNight != now.lock.isNight {
        refresh(fresh)
      }
      return fresh
    }

    private func leave(read: Snapshot? = nil) {
      stopHearing()
      move(MoveCause(tab: journey?.tab), back: true, read: read) {
        if case .back = page?.wayOut { $0.back() } else { $0.close() }
      }
    }

    var settings: MoveSettings {
      MoveSettings(
        reduceMotion: reduceMotion, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
        afterLock: now.lock.isNight)
    }

    func beginDragBack() {
      touches += 1
      drags += 1
      draggedFrom = visit
      draggingBack = true
    }

    func dragBack(_ drag: BackDrag) {
      if draggedFrom == visit { draggedBack = drag.moved(settings) }
    }

    /// Lets go. The page leaves as the arrow would have it leave, or goes back to its place.
    func endDragBack(_ drag: BackDrag?, width: Double) {
      touches += 1
      // The lock or the morning may have changed the page under the finger.
      if draggedFrom == visit, let drag, drag.leaves(width: width) {
        host.saw(.wayOut)
        leave()
      } else {
        withAnimation(.smooth(duration: StageNumbers.fade)) { draggedBack = 0 }
      }
      // A button under the finger may hear that it was let go a moment later.
      let mine = drags
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.settles))
        if mine == drags { draggingBack = false }
      }
    }

    func show(_ tab: Page.Tab) {
      finger.tapped(Finger.wayOut, at: Self.seconds)
      host.saw(.tab(tab))
      move(MoveCause()) { $0.show(tab, now) }
    }

    func pull(_ drag: CGSize, ended: Bool) {
      let lock = LockDrag(drag.height, across: drag.width)
      touches += 1
      if !ended {
        pulled = lock.points
        return
      }
      for case .dragToLock(let id, _, _) in page?.parts ?? [] where lock.locks { send(.tap(id)) }
      withAnimation(.smooth(duration: StageNumbers.fade)) { pulled = 0 }
    }

    /// Picks the movement from the two pages and why, then makes the change.
    func move(
      _ cause: MoveCause, back: Bool = false, to fresh: Snapshot? = nil, read: Snapshot? = nil,
      _ change: (inout Journey) -> Void
    ) {
      guard let before = page, var next = journey else { return }
      change(&next)
      let moment = fresh ?? read ?? now
      guard let after = next.page(moment) else { return }
      let changed = before.id != after.id || fresh != nil
      let settings = MoveSettings(
        reduceMotion: reduceMotion, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
        afterLock: moment.lock.isNight)
      motion = Movement.between(before, after, cause).motion(settings)
      goingBack = back
      let leaving = Leaving(motion, back: back, turned: turned)
      if before.id != after.id {
        arriving = true
        underway.forget()
        atWork = []
        turn += 1
      }
      let change: @MainActor () -> Void = {
        withAnimation(leaving.motion.animation) {
          journey = next
          now = moment
          draggedBack = 0
          if changed {
            visit += 1
            rearranging.end()
            between.forget()
            finger.turnedThePage()
          }
          if before.layout != after.layout { pictures += 1 }
        }
        guard arriving else { return }
        let arrived = visit
        Task {
          try? await Task.sleep(for: .seconds(StageNumbers.settles))
          if arrived == visit { arriving = false }
        }
      }
      // The page on its way out has to hear how it leaves before it goes.
      if let now = handover.ask(change, as: leaving) { Task { now() } }
    }
  }
#endif
