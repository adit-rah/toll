#if canImport(SwiftUI)
  import Pages
  import StageRules
  import SwiftUI

  /// How `Going` is seen: the next page is drawn out of sight, the old one fades, iPhone says when it
  /// has, and the next one comes.
  extension StageView {
    /// Another page has been asked for, and the one on show has been drawn as it leaves.
    func leaveOff(in room: Room) {
      let leaving = shown.leaving
      let goesAsOne = leaving.asOne && !isPushed && leaving.motion.seconds > 0
      // Once it has begun every page goes this way, or nothing would bring the last one back into sight.
      guard goesAsOne || going.step != .not, shown.readyNext() else { return arrive(in: room) }
      going.asked(barStays: hasBarOnBoth)
      readySky = SkyFrames()
      let mine = shown.readied?.visit
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.readiesAtMost))
        if mine == shown.readied?.visit { isReady(in: room) }
      }
    }

    /// The next page, and where it has put its words by now.
    struct Readying: Equatable {
      let visit: Int?
      let sky: SkyFrames
    }

    /// Measured, a page is drawn once more, with its view. This runs when iPhone has time again after that.
    func makeReady(in room: Room) async {
      guard let next = shown.readied else { return }
      if next.page.layout != .list, readySky.landBegins == nil { return }
      try? await Task.sleep(for: .seconds(StageNumbers.onePicture))
      if !Task.isCancelled { isReady(in: room) }
    }

    private func isReady(in room: Room) {
      var next = going
      switch next.ready() {
      case .wait: going = next
      case .come:
        going = next
        come(in: room)
      case .fade:
        let fade = next.fade
        withAnimation(.easeOut(duration: shown.leaving.motion.wordsLeave)) {
          going = next
        } completion: {
          hasFaded(fade, in: room)
        }
        // iPhone may never say it, when the app was left half-way.
        Task {
          try? await Task.sleep(for: .seconds(StageNumbers.fadesAtMost))
          hasFaded(fade, in: room)
        }
      }
    }

    private func hasFaded(_ fade: Int, in room: Room) {
      if going.faded(fade) == .come { come(in: room) }
    }

    private func come(in room: Room) {
      let motion = shown.leaving.motion
      arrive(in: room)
      let mine = visit
      Task {
        // It stands in its place by then. Seen sooner, it would slide there.
        try? await Task.sleep(for: .seconds(StageNumbers.onePicture))
        guard mine == visit else { return }
        withAnimation(.easeOut(duration: motion.seconds - motion.wordsLeave)) { going.comes() }
      }
    }

    private var hasBarOnBoth: Bool { page?.tab != nil && shown.coming?.page.tab != nil }

    /// What a finger has begun to push goes on as it was pushed.
    var isPushed: Bool { shown.leaving.dragged && shown.under != nil }

    /// Another page is about to come by a movement of its own, over what a finger has moved.
    private var goesAnotherWay: Bool { shown.coming != nil && !shown.leaving.dragged }

    /// What moves the pages.
    var followed: Drag? { goesAnotherWay ? nil : drag }

    /// Where a page lies among them. One that leaves another way does so from where the finger had it.
    func lies(_ sheet: Sheet, _ room: Room) -> Double {
      // One that's drawn before it's seen is further away than a finger ever uncovers.
      (sheet.place == .readied ? -2 : sheet.isBeside ? -1 : 0) * room.width
        + (goesAnotherWay ? drag.page.seen(at: Self.seconds) : 0)
    }

    /// What stays from one page to the next goes over to its colors as that comes.
    var goesOver: Animation? {
      shown.leaving.asOne ? .easeOut(duration: shown.leaving.motion.wordsLeave) : nil
    }
  }
#endif
