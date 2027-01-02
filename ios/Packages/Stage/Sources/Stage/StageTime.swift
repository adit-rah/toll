#if canImport(SwiftUI)
  import Foundation
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// How a page that stays changes, and what the clock and the host change with nobody touching it.
  extension StageView {
    /// What begins the wait of a page that's left alone again.
    struct Alone: Equatable {
      let visit: Int
      let touches: Int
      let isOnScreen: Bool
      let voiceOver: Bool
    }

    /// Everything that changes on a page that stays, in one movement. `page` is what it changes to.
    func rearrange(
      to page: Page?, _ seconds: Double = StageNumbers.rearranges, _ change: () -> Void
    ) {
      let motion = Movement.restMoves(
        shown.newest.page, page, slides: settings.slides, in: seconds
      ).map { Animation.easeInOut(duration: $0.to - $0.from).delay($0.from) }
      rearranging.begin(motion, for: seconds, at: Self.seconds, change)
    }

    func follow(_ change: () -> Void) { rearranging.follow(at: Self.seconds, change) }

    /// The page as things stand now, where someone has gone. What the lock did has its own movement.
    func draw(_ fresh: Snapshot) {
      let before = shown.newest.now
      let cause = MoveCause(from: before, to: fresh)
      if cause.isTheLock { return move(cause, to: fresh) { _ in } }
      play(from: before, to: fresh)
      shown.draw(journey?.page(fresh), fresh)
    }

    /// Whether the page waits for the answer to a tap, and is only then drawn again, whole. The lock
    /// waits for nobody.
    func waits(at fresh: Snapshot) -> Bool {
      between.holds && !MoveCause(from: shown.newest.now, to: fresh).isTheLock
    }

    func refresh() {
      let revision = host.revision
      let fresh = host.snapshot()
      if waits(at: fresh) { return }
      // Read after everything the host has said so far, so it needn't be read again for that.
      caughtUp = revision
      // The same look: everything on the page is as it is there.
      let (before, read) = shown.newest
      if fresh.now == read.now { return }
      if let before, let after = journey?.page(fresh), Movement.rearranges(before, after) {
        rearrange(to: after) { draw(fresh) }
      } else {
        draw(fresh)
      }
    }

    /// Tells the window what the light does, where something happened that moves it. With Reduce Motion it
    /// begins nothing: the night goes with its page, and the evening comes with the next. One that was on
    /// its way as that was turned on goes with its page too: taken off it, there was the moon at once.
    func play(from before: Snapshot, to fresh: Snapshot) {
      if reduceMotion { return }
      if ProcessInfo.processInfo.isLowPowerModeEnabled {
        playing = nil
        return
      }
      let next =
        PictureMoment.next(
          after: playing, before, fresh, on: page,
          light: sky.land.flatMap { page?.light(over: $0) }, at: .now)
        ?? playing?.still(from: before, to: fresh, at: .now)
      if next != playing { playing = next }
    }

    /// What the light waits for: a page that comes with it, or the one that's there.
    struct LightWaits: Equatable {
      let turns: Int?
      let hasBegun: Bool?
      let visit: Int
    }

    /// It begins once the page it moves on has been drawn, however long that takes: this runs when iPhone
    /// has time again.
    func beginPlaying() async {
      guard playing?.hasBegun == false, shown.coming == nil else { return }
      try? await Task.sleep(for: .seconds(StageNumbers.onePicture))
      if Task.isCancelled { return }
      playing?.begin(at: .now.advanced(by: .seconds(StageNumbers.lightWaits)))
    }

    func finishPlaying() async {
      guard let ends = playing?.ends else { return }
      try? await Task.sleep(until: ends, clock: .continuous)
      if !Task.isCancelled { playing = nil }
    }

    /// The host changed by itself. A page on its way, or one under a finger, is left to arrive first.
    func catchUp() async {
      while arriving || draggingBack {
        try? await Task.sleep(for: .seconds(StageNumbers.settles))
        if Task.isCancelled { return }
      }
      if caughtUp == host.revision { return }
      let before = page
      refresh()
      turnOver(from: before)
    }

    /// Back from another app, at whatever hour it is by now.
    func cameBack() {
      // They've come to see the page.
      faded = false
      refresh()
      touches += 1
      if isNight { host.dimScreen() }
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
      var alone = LeftAlone(at: Self.seconds)
      while let next = alone.look(at: Self.seconds, isCovered: cover.isUp) {
        try? await Task.sleep(for: .seconds(next))
        if Task.isCancelled { return }
      }
      send(.leftAlone)
      if mayGoBlack { withAnimation(.fades) { faded = true } }
    }
  }
#endif
