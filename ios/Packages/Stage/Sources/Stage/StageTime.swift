#if canImport(SwiftUI)
  import Foundation
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// How a page that stays changes, and what the clock and the host change with nobody touching it.
  extension StageView {
    /// Everything that changes on a page that stays, in one movement.
    func rearrange(_ seconds: Double = StageNumbers.rearranges, _ change: () -> Void) {
      let motion = settings.slides ? Animation.easeInOut(duration: seconds) : nil
      rearranging.begin(motion, for: seconds, at: Self.seconds, change)
    }

    func follow(_ change: () -> Void) { rearranging.follow(at: Self.seconds, change) }

    func refresh(_ read: Snapshot? = nil) {
      let revision = host.revision
      let fresh = read ?? host.snapshot()
      let lockHappened = !now.lock.isLocked && !now.lock.isNight && fresh.lock.isLocked
      let morning = now.lock.isNight && !fresh.lock.isNight
      // It's read again with the answer to the tap, and drawn whole.
      if between.holds, !lockHappened, !morning { return }
      // Read after everything the host has said so far, so it needn't be read again for that.
      if read == nil { caughtUp = revision }
      // The same look: everything on the page is as it is there.
      if fresh.now == now.now { return }
      let still = reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled
      if !still, let moment = PictureMoment.between(now, fresh) { playing = moment }
      if lockHappened || morning {
        let cause = MoveCause(lockHappened: lockHappened, firstLookThisMorning: morning)
        move(cause, to: fresh) { _ in }
      } else if let page, let after = journey?.page(fresh), Movement.rearranges(page, after) {
        rearrange { now = fresh }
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
