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
        rearrange(
          to: turned, turned == only ? StageNumbers.turns : StageNumbers.rearranges, change)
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
      rearrange(to: journey?.page(stands)) {
        if between.answered(token, newest: journey?.page(stands)) {
          felt.feel(isRefusal: true, atNight: light.isNight)
        }
        if !waits(at: stands) { draw(stands) }
      }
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
        if mayGoBlack { withAnimation(.fades) { faded = true } }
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
      // Also by the arrow, while it's still on its way back from a finger.
      let dragged = shown.under != nil
      if dragged { take(width: drag.page.width) }
      move(MoveCause(tab: journey?.tab), back: true, dragged: dragged, wayOut)
    }

    private func wayOut(_ journey: inout Journey) {
      if case .back = page?.wayOut { journey.back() } else { journey.close() }
    }

    var settings: MoveSettings { settings(at: now) }

    private func settings(at moment: Snapshot) -> MoveSettings {
      MoveSettings(
        reduceMotion: reduceMotion, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
        afterLock: moment.isTheirNight)
    }

    func beginDragBack(width: Double) {
      touches += 1
      drags += 1
      draggedFrom = visit
      draggingBack = true
      guard settings.slides, shown.goes == nil, isWhereTheyAre, var back = journey else { return }
      wayOut(&back)
      let fresh = host.snapshot()
      // It may still be on its way back from the last finger, or on its way in.
      if shown.left != nil { drag = Drag(drag.page.beside(at: Self.seconds)) }
      take(width: width)
      if shown.under == nil { underSky = SkyFrames() }
      shown.uncover(back.page(fresh), fresh, scrolled: back.scrolled)
    }

    /// Another page is about to come by a movement of its own, over what a finger has moved.
    private var goesAnotherWay: Bool { shown.coming != nil && !shown.leaving.dragged }

    /// What moves the pages.
    var followed: Drag? { goesAnotherWay ? nil : drag }

    /// Where a page lies among them. One that leaves another way does so from where the finger had it.
    func lies(_ sheet: Sheet, _ room: Room) -> Double {
      (sheet.isBeside ? -room.width : 0)
        + (goesAnotherWay ? drag.page.seen(at: Self.seconds) : 0)
    }

    private func take(width: Double) {
      drag.slides = nil
      drag.page.take(width: width, at: Self.seconds)
    }

    func dragBack(_ finger: BackDrag) {
      if draggedFrom == visit, shown.under != nil { drag.page.follow(finger.moved(settings)) }
    }

    /// Lets go. The page leaves as the arrow would have it leave, or goes back to its place.
    func endDragBack(_ finger: BackDrag?, width: Double) {
      touches += 1
      // The lock or the morning may have changed the page under the finger.
      if draggedFrom == visit, isWhereTheyAre, let finger, finger.leaves(width: width) {
        host.saw(.wayOut)
        leave()
      } else {
        drag.slides = .slides(StageNumbers.fallsBack)
        drag.page.fallBack(for: StageNumbers.fallsBack, at: Self.seconds)
      }
      // A button under the finger may hear that it was let go a moment later.
      let mine = drags
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.settles))
        if mine == drags { draggingBack = false }
        try? await Task.sleep(for: .seconds(StageNumbers.fallsBack))
        // Out of sight by now, unless another finger has come.
        if mine == drags { shown.cover() }
      }
    }

    func show(_ tab: Page.Tab) {
      finger.tapped(Finger.wayOut, at: Self.seconds)
      host.saw(.tab(tab))
      move(MoveCause()) { $0.show(tab, now) }
    }

    /// Someone is on another page from here on, or the lock has turned. Picks the movement from the two
    /// pages and why, and the next one comes by it.
    func move(
      _ cause: MoveCause, back: Bool = false, dragged: Bool = false, to fresh: Snapshot? = nil,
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
        if !between.holds { rearrange(to: next.page(moment)) { draw(moment) } }
        return
      }
      if !stays { turn += 1 }
      arriving = true
      play(from: shown.newest.now, to: moment)
      // What a finger has begun to push goes on as it was pushed.
      let movement = dragged ? .push : Movement.between(before, after, cause)
      let leaving = Leaving(
        movement.motion(settings(at: moment)), back: back, toView: after.layout != .list,
        bringsView: before.layout == .list && after.layout != .list,
        dragged: dragged, asOne: reduceMotion || shown.goes != nil)
      shown.turn(to: after, moment, leaving: leaving)
    }

    /// The page on show goes and the next one comes. As one, that isn't seen before it's drawn.
    func arrive(in room: Room) {
      let motion = shown.leaving.motion
      let lands = (stood: stand.stood, comes: shown.coming.flatMap { land($0, room) })
      let goesDown = lands.stood.flatMap { stood in lands.comes.map { $0 > stood } } ?? false
      // What a finger has begun to push goes on as it was pushed.
      let isPushed = shown.leaving.dragged && shown.under != nil
      withAnimation(shown.leaving.asOne && !isPushed ? nil : motion.animation) {
        let (under, before) = (shown.under?.visit, shown.goes?.visit)
        guard shown.arrive(moving: playing != nil, down: goesDown) else { return }
        if visit == under {
          (leftSky, sky) = (sky, underSky)
          drag.slides = .slides(motion.seconds)
          drag.page.goOff(for: motion.seconds, at: Self.seconds)
        } else {
          if let goes = shown.goes {
            if goes.visit != before { leftSky = sky }
            (sky, turning) = (SkyFrames(), Turning(shown.leaving.motion))
          }
          drag = Drag()
        }
        if shown.leaving.asOne, shown.goes == nil { playing = nil }
        // What goes keeps the one it had, and stays where it is unless both show the view.
        if !shown.viewGoesOn { stand = Stand() }
        rearranging.end()
        between.forget()
        finger.turnedThePage()
      }
      let arrived = visit
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.settles))
        if arrived == visit { arriving = false }
      }
      guard let left = shown.left?.visit else { return }
      Task {
        try? await Task.sleep(for: .seconds(motion.seconds))
        // Unless another finger has come, or another page.
        guard left == shown.left?.visit else { return }
        shown.forgetLeft()
        drag = Drag()
      }
    }
  }
#endif
