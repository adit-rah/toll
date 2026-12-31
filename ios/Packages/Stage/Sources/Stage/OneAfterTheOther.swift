#if canImport(SwiftUI)
  import Pages
  import StageRules
  import SwiftUI

  /// How `Going` is seen: the old page fades, iPhone says when it has, and the next one comes.
  extension StageView {
    /// Another page has been asked for, and the one on show has been drawn as it leaves.
    func leaveOff(in room: Room) {
      let leaving = shown.leaving
      let goesAsOne = leaving.asOne && !isPushed && leaving.motion.seconds > 0
      // Once it has begun every page goes this way, or nothing would bring the last one back into sight.
      guard goesAsOne || going.step != .not else { return arrive(in: room) }
      var next = going
      switch next.asked(barStays: hasBarOnBoth) {
      case .fade:
        withAnimation(.easeOut(duration: leaving.motion.wordsLeave)) {
          going = next
        } completion: {
          faded(next.fade, in: room)
        }
        // iPhone may never say it, when the app was left half-way.
        Task {
          try? await Task.sleep(for: .seconds(StageNumbers.fadesAtMost))
          faded(next.fade, in: room)
        }
      case .wait: going = next
      case .come: come(in: room)
      }
    }

    private func faded(_ fade: Int, in room: Room) {
      if going.waits(for: fade) { come(in: room) }
    }

    private func come(in room: Room) {
      let motion = shown.leaving.motion
      going.came(barStays: hasBarOnBoth)
      arrive(in: room)
      let mine = visit
      Task {
        // This runs when iPhone has time again, so the page has been drawn.
        try? await Task.sleep(for: .seconds(StageNumbers.onePicture))
        guard mine == visit else { return }
        withAnimation(.easeOut(duration: motion.seconds - motion.wordsLeave)) { going.drawn() }
      }
    }

    private var hasBarOnBoth: Bool { page?.tab != nil && shown.coming?.page.tab != nil }

    /// What a finger has begun to push goes on as it was pushed.
    var isPushed: Bool { shown.leaving.dragged && shown.under != nil }

    /// What stays from one page to the next goes over to its colors as that comes.
    var goesOver: Animation? {
      shown.leaving.asOne ? .easeOut(duration: shown.leaving.motion.wordsLeave) : nil
    }
  }
#endif
