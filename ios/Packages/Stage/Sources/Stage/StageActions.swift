#if canImport(SwiftUI)
  import Foundation
  import Look
  import Pages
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
      // An answer may come for a page that's still on its way.
      let (newest, read) = shown.newest
      guard let before = newest, var tapped = journey else { return }
      let steps = tapped.tap(input, fresh, drawn: shown.read(by: input))
      guard let token = between.start(input, steps, at: .now) else {
        // Its button says that it's still at it.
        host.saw(.ignored(input, on: pageID))
        return
      }
      host.saw(.input(input, on: before.id))
      let after = tapped.page(fresh)
      let turned = between.tapped(before, input, steps, newest: after, token: token)
      let only = before.turned(by: input, newest: { after })
      if only != before, input.isFelt { felt.feel(atNight: light.isNight) }
      let change = {
        journey = tapped
        if between.holds { shown.draw(turned, read) } else { draw(fresh) }
      }
      let isHeld = finger.isHolding(at: Self.seconds)
      if input.isSeenMoving(steps, from: before, to: turned, held: isHeld) {
        rearrange(turned == only ? StageNumbers.turns : StageNumbers.rearranges, change)
      } else {
        var atOnce = Transaction()
        atOnce.disablesAnimations = true
        withTransaction(atOnce, change)
      }
      turnOver(from: before)
      Task {
        let first = turn
        let isBehind = await Walk.carryOut(steps) {
          turn
        } turn: {
          run($0)
        } hear: {
          send($0)
        } by: { now in
          if case .send = now[0] { return await host.carryOut(together: now) }
          return await host.carryOut(now[0]).map { [$0] } ?? []
        }
        // A page that turns stays as it was touched until it's gone, and forgets the tap by itself.
        if turn == first {
          answer(token, steps.allSatisfy(\.onlyShows) ? fresh : nil)
        } else if isBehind {
          // The page they've gone to was drawn before this was done.
          caughtUp = nil
          await catchUp()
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
      let before = page
      caughtUp = host.revision
      let stands = read ?? host.snapshot()
      rearrange {
        if between.answered(token, newest: journey?.page(stands)) {
          felt.feel(isRefusal: true, atNight: light.isNight)
        }
        if !waits(at: stands) { draw(stands) }
      }
      if !between.holds { letGo() }
      turnOver(from: before)
    }

    func turnOver(from before: Page?) {
      guard let before, let page, Movement.startsOver(before, page) else { return }
      turnedOver += 1
      journey?.scrolled = 0
      finger.turnedThePage()
    }

    /// The clock a finger's touch is timed by.
    static var seconds: Double { ProcessInfo.processInfo.systemUptime }

    private func run(_ steps: [PageStep]) {
      if steps == [.fade] {
        // Black over a page would leave VoiceOver reading what nobody can see.
        if !voiceOver { withAnimation(.fades) { faded = true } }
        return
      }
      let goesOn = if case .go? = steps.last { true } else { false }
      if !goesOn { stopHearing() }
      // How things stand after what the tap asked for. The next page is drawn from it, and the one
      // that goes isn't drawn again first.
      caughtUp = host.revision
      let read = host.snapshot()
      let cause = MoveCause(from: now, to: read, tab: journey?.tab)
      move(cause, back: !goesOn, to: read) { $0.follow(steps, read) }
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
      guard isWhereTheyAre, finger.means(Finger.wayOut) else { return }
      finger.tapped(Finger.wayOut, at: Self.seconds)
      host.saw(.wayOut)
      leave()
    }

    /// Not in the moment before the next page comes: the arrow is still the old one's then.
    private var isWhereTheyAre: Bool { page?.id == pageID }

    private func leave() {
      stopHearing()
      move(MoveCause(tab: journey?.tab), back: true) {
        if case .back = page?.wayOut { $0.back() } else { $0.close() }
      }
    }

    var settings: MoveSettings { settings(at: now) }

    private func settings(at moment: Snapshot) -> MoveSettings {
      MoveSettings(
        reduceMotion: reduceMotion, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
        afterLock: moment.lock.isNight)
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
      if draggedFrom == visit, isWhereTheyAre, let drag, drag.leaves(width: width) {
        host.saw(.wayOut)
        leave()
      } else {
        withAnimation(.fallsBack) { draggedBack = 0 }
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

    /// `from` is the visit whose light it is. The lock may come while it's pulled, and the finger goes on.
    func pull(_ drag: CGSize, ended: Bool, from: Int) {
      if from != visit { return }
      let lock = LockDrag(drag.height, across: drag.width)
      touches += 1
      if !ended {
        pulled = lock.points
        return
      }
      for case .dragToLock(let id, _, _) in page?.parts ?? [] where lock.locks {
        send(.tap(id), from: page?.id)
      }
      // It stays down until the lock has answered. The page that comes then has no light to pull.
      if !between.holds { letGo() }
    }

    private func letGo() {
      if pulled > 0 { withAnimation(.fallsBack) { pulled = 0 } }
    }

    /// Someone is on another page from here on, or the lock has turned. Picks the movement from the two
    /// pages and why, and the next one comes by it.
    func move(
      _ cause: MoveCause, back: Bool = false, to fresh: Snapshot? = nil,
      _ change: (inout Journey) -> Void
    ) {
      guard let before = page, var next = journey else { return }
      let from = next.pageID
      change(&next)
      let moment = fresh ?? shown.newest.now
      guard let after = next.page(moment) else { return }
      let stays = next.pageID == from
      if cause.isTheLock { next.opensAtTheTop() }
      journey = next
      if stays, !cause.isTheLock {
        if !between.holds { rearrange { draw(moment) } }
        return
      }
      if !stays { turn += 1 }
      arriving = true
      play(from: now, to: moment)
      let motion = Movement.between(before, after, cause).motion(settings(at: moment))
      shown.turn(to: after, moment, leaving: Leaving(motion, back: back))
    }

    /// The page on show has been drawn as it leaves, so it goes and the next one comes.
    func arrive() {
      withAnimation(shown.leaving.motion.animation) {
        guard shown.arrive() else { return }
        (draggedBack, pulled) = (0, 0)
        rearranging.end()
        between.forget()
        finger.turnedThePage()
      }
      let arrived = visit
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.settles))
        if arrived == visit { arriving = false }
      }
    }
  }
#endif
