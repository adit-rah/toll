#if canImport(SwiftUI)
  import Foundation
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// What a tap does, how one page gives way to the next, and what the clock changes.
  extension StageView {
    func send(_ input: PageInput) {
      if input != .leftAlone { touches += 1 }
      // The finger that drags the page away came down on a button, and didn't mean it.
      if draggingBack, input.isTouch { return }
      if let id = Controls.id(of: input), justChanged.contains(id) {
        host.saw(.ignored(input, on: pageID))
        return
      }
      // Read now, not when the page was drawn.
      let fresh = host.snapshot()
      let before = page
      var tapped = journey
      guard let steps = tapped?.tap(input, fresh),
        let token = underway.start(input, steps, at: ContinuousClock.now)
      else {
        // Its button says that it's still at it.
        host.saw(.ignored(input, on: pageID))
        return
      }
      journey = tapped
      if steps.isOnce { showWork() }
      host.saw(.input(input, on: before?.id ?? pageID))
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
        // A page that has turned was drawn from how things stand by then.
        if turn == first { refresh(steps.allSatisfy(\.onlyShows) ? fresh : nil) }
        turnOver(from: before)
        guard voiceOver else { return }
        // A new page is only on show a moment after its step.
        try? await Task.sleep(for: .seconds(StageNumbers.deafOnArrival))
        if let page, let words = Reading.atOnce(page, after: input, steps) {
          var said = AttributedString(words)
          said.accessibilitySpeechAnnouncementPriority = .high
          AccessibilityNotification.Announcement(said).post()
        }
      }
    }

    /// What takes longer than a moment says so on its button.
    private func showWork() {
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.atWorkShows))
        atWork = underway.atWork
      }
    }

    private func turnOver(from before: Page?) {
      if let before, let page, Movement.startsOver(before, page) { turnedOver += 1 }
    }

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
    func holdChanged(from before: Controls?, to after: Controls?) {
      guard let before, let after else { return }
      let changed = after.changed(since: before)
      if changed.isEmpty { return }
      justChanged = changed
      changes += 1
      let mine = changes
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.deafOnArrival))
        if mine == changes { justChanged = [] }
      }
    }

    /// A page left while the microphone is on turns it off.
    private func stopHearing() {
      let listening = page?.parts.contains { if case .listening = $0 { true } else { false } }
      guard listening == true else { return }
      Task { _ = await host.carryOut(.stopListening) }
    }

    /// The arrow or the close, however it was reached.
    func takeWayOut() {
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

    private var settings: MoveSettings {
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
        takeWayOut()
      } else {
        withAnimation(.smooth(duration: StageNumbers.fade)) { draggedBack = 0 }
      }
      // A button under the finger may hear that it was let go a moment later.
      let mine = drags
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.deafOnArrival))
        if mine == drags { draggingBack = false }
      }
    }

    func show(_ tab: Page.Tab) {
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
      let heard = Leaving(motion, back: goingBack)
      motion = Movement.between(before, after, cause).motion(settings)
      goingBack = back
      let leaving = Leaving(motion, back: back)
      if before.id != after.id {
        // A tap meant for the page before must not land on this one.
        deaf = true
        underway.forget()
        atWork = []
        turn += 1
      }
      let change: @MainActor () -> Void = {
        withAnimation(leaving.motion.animation) {
          journey = next
          now = moment
          draggedBack = 0
          if changed { visit += 1 }
          if before.layout != after.layout { pictures += 1 }
        }
        guard deaf else { return }
        let arrived = visit
        Task {
          try? await Task.sleep(for: .seconds(StageNumbers.deafOnArrival))
          if arrived == visit { deaf = false }
        }
      }
      // The page on its way out has to hear how it leaves before it goes.
      if let now = handover.ask(change, as: leaving, heard: heard) { Task { now() } }
    }

    // MARK: - Time

    func refresh(_ read: Snapshot? = nil) {
      let revision = host.revision
      let fresh = read ?? host.snapshot()
      // Read after everything the host has said so far, so it needn't be read again for that.
      if read == nil { caughtUp = revision }
      // The same look: everything on the page is as it is there.
      if fresh.now == now.now { return }
      let lockHappened = !now.lock.isLocked && !now.lock.isNight && fresh.lock.isLocked
      let morning = now.lock.isNight && !fresh.lock.isNight
      let still = reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled
      if !still, let moment = PictureMoment.between(now, fresh) { playing = moment }
      if lockHappened || morning {
        let cause = MoveCause(lockHappened: lockHappened, firstLookThisMorning: morning)
        move(cause, to: fresh) { _ in }
      } else {
        now = fresh
      }
    }

    func finishPlaying() async {
      guard let seconds = playing?.seconds else { return }
      try? await Task.sleep(for: .seconds(seconds + StageNumbers.fade))
      if !Task.isCancelled { playing = nil }
    }

    /// The host changed by itself. A page on its way, or one under a finger, is left to arrive first.
    func catchUp() async {
      while deaf || draggingBack {
        try? await Task.sleep(for: .seconds(StageNumbers.deafOnArrival))
        if Task.isCancelled { return }
      }
      if caughtUp == host.revision { return }
      let before = page
      refresh()
      turnOver(from: before)
    }

    /// Back from another app, at whatever hour it is by now.
    func cameBack() {
      refresh()
      touches += 1
      if now.lock.isNight { host.dimScreen() }
    }

    func keepTime() async {
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(Wake.after(page, now.now)))
        if Task.isCancelled { return }
        refresh()
        if let look = Look.again(now) {
          _ = await host.carryOut(look)
          refresh()
        }
      }
    }

    /// Left alone, a page is told. After the lock it also fades to black, and nothing changes.
    func waitAlone() async {
      try? await Task.sleep(for: .seconds(Metrics.HalfAsleep.fadeAfterSeconds))
      if Task.isCancelled { return }
      send(.leftAlone)
      // Black over a page would leave VoiceOver reading what nobody can see.
      if light.isNight, !voiceOver {
        withAnimation(.easeInOut(duration: StageNumbers.fade)) { faded = true }
      }
    }
  }
#endif
