#if canImport(SwiftUI)
  import Pages
  import StageRules
  import SwiftUI

  /// With Reduce Motion one page goes, and then the next one comes. That takes its place at once, unseen,
  /// and all the work is done while the old one still stands there whole. After that only `Turning`
  /// changes, so nothing is worked out while the screen is empty.
  extension StageView {
    /// Another page has been asked for, and the one on show has been drawn as it leaves.
    func leaveOff(in room: Room) {
      // The one that's coming is let in first.
      if shown.passes { return }
      arrive(in: room)
      if !shown.waits { return }
      let mine = visit
      Task {
        try? await Task.sleep(for: .seconds(StageNumbers.drawnAtMost))
        if mine == visit { await passOver(in: room) }
      }
    }

    /// The page that isn't seen yet, and where it has put its words by now.
    struct Drawn: Equatable {
      let visit: Int?
      let sky: SkyFrames
    }

    /// Each time it's measured a page is drawn once more, with its view, and this begins again. It runs when
    /// iPhone has time after that. Not every page says where its land begins, so nothing waits for that.
    func passOnceDrawn(in room: Room) async {
      guard shown.waits else { return }
      try? await Task.sleep(for: .seconds(StageNumbers.onePicture))
      if !Task.isCancelled { Task { await passOver(in: room) } }
    }

    private func passOver(in room: Room) async {
      let motion = shown.leaving.motion
      guard shown.pass() else { return }
      // The whole stage is worked out for that. Begun with it, the way would be over before it was seen.
      try? await Task.sleep(for: .seconds(StageNumbers.onePicture))
      withAnimation(.linear(duration: motion.seconds)) { turning.way = 1 }
      try? await Task.sleep(for: .seconds(motion.seconds))
      shown.passed()
      playing = nil
      // Asked for on the way.
      if shown.coming != nil { leaveOff(in: room) }
    }

    /// The light on its way moves on the page before, and goes with it.
    func light(on sheet: Sheet) -> PictureMoment? {
      shown.goes == nil || sheet.place == .goes ? playing : nil
    }

    /// What stays from one page to the next goes over to its colors.
    var goesOver: Animation? {
      shown.passes ? .easeOut(duration: shown.leaving.motion.seconds) : nil
    }
  }

  /// How far it is from one page to the next, with Reduce Motion. Only what's seen of each reads it, so the
  /// pages aren't worked out again on the way.
  @MainActor @Observable final class Turning {
    var way = 1.0
    /// The share of it that the old page takes to go.
    let leaves: Double

    /// There, wherever that is.
    init() { leaves = StageNumbers.wordsLeave }

    /// About to begin.
    init(_ motion: Motion) { (way, leaves) = (0, motion.wordsLeave / motion.seconds) }
  }

  struct InTurn: ViewModifier {
    let turning: Turning
    /// Nil for what stays.
    let sheet: Sheet?

    func body(content: Content) -> some View {
      content.modifier(Shows(way: turning.way, leaves: turning.leaves, sheet: sheet))
    }
  }

  private struct Shows: ViewModifier, Animatable {
    var way: Double
    let leaves: Double
    let sheet: Sheet?
    nonisolated var animatableData: Double {
      get { way }
      set { way = newValue }
    }

    func body(content: Content) -> some View {
      // It fades as one, or what a page's foot covers is seen through it.
      content.compositingGroup().opacity(sheet?.shows(at: way, leaves: leaves) ?? 1)
    }
  }
#endif
