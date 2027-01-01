#if canImport(SwiftUI)
  import StageRules
  import SwiftUI

  /// What moves on a page that stays. Between pages it's `Motion`.
  extension Animation {
    /// A control under the finger.
    static let turns = easeInOut(duration: StageNumbers.turns)
    static let fades = easeInOut(duration: StageNumbers.fade)
    /// How a page slides, whoever moves it.
    static func slides(_ seconds: Double) -> Animation {
      let (first, second) = (Slide.first, Slide.second)
      return .timingCurve(first.x, first.y, second.x, second.y, duration: seconds)
    }
  }

  extension Motion {
    /// How the words and buttons of one page give way to the next. The picture is behind them and
    /// stays in sight. A tap on the way counts for the page that's coming. Always the same kind of
    /// transition, with other values: iPhone gives a view that's there no other kind, so a page that
    /// had come by a fade faded when it had to slide.
    func transition(goes: Double, wordsCome: (from: Double, to: Double)? = nil) -> AnyTransition {
      let come = wordsCome ?? (wordsLeave, seconds)
      var (comes, leaves) = (Passing(), Passing(isLeaving: true))
      var (coming, leaving): (Animation?, Animation?) = (
        .easeOut(duration: come.to - come.from).delay(come.from), .easeOut(duration: wordsLeave)
      )
      switch shape {
      // None, and not one that takes no time: with that a page under a finger was a step behind it.
      case .system: (coming, leaving) = (nil, nil)
      case .push:
        (comes.across, leaves.across) = (goes > 0 ? -1 : 1, goes)
        (coming, leaving) = (slide, slide)
      case .open:
        (comes.scale, leaves.scale, comes.opacity, leaves.opacity) = (
          StageNumbers.opensFrom, StageNumbers.opensFrom, 0, 0
        )
      case .step, .tilt, .fade, .dim, .set, .rise: (comes.opacity, leaves.opacity) = (0, 0)
      }
      return .asymmetric(
        insertion: .modifier(active: comes, identity: Passing()).animation(coming),
        removal: .modifier(active: leaves, identity: Passing()).animation(leaving))
    }

    private var slide: Animation { .slides(seconds) }

    /// It ends when it says it does. A spring creeps on for as long again, and the page still moves.
    var animation: Animation? {
      switch shape {
      case .system: nil
      case .push: slide
      default: .easeOut(duration: seconds)
      }
    }
  }

  extension AnyTransition {
    /// For the pages a finger moves. The same kind as the others.
    @MainActor static var still: AnyTransition {
      Movement.iPhonesOwn.motion(MoveSettings()).transition(goes: 0)
    }
  }

  extension Leaving {
    /// How the view goes to where the next page's words let it stand, and what hangs in its sky with it.
    /// Most of the way at once, so the near land is clear of those words as they come.
    func view(from old: Double, to new: Double) -> Animation {
      let moves = viewMoves(from: old, to: new)
      return .slides(moves.to - moves.from).delay(moves.from)
    }

    /// How the words of the page go, and those of the next come.
    var words: AnyTransition { motion.transition(goes: goes, wordsCome: wordsCome) }

    /// How its picture goes: it fades off the next one, which is there at once, or is gone before that
    /// comes.
    var picture: AnyTransition {
      .asymmetric(
        insertion: .modifier(active: Passing(opacity: asOne ? 0 : 1), identity: Passing())
          .animation(fades(pictureComes)),
        removal: .modifier(active: Passing(opacity: 0, isLeaving: true), identity: Passing())
          .animation(goesAway))
    }

    /// The old page's picture, and what turns to the next one's colors with it.
    var goesAway: Animation { fades(pictureGoes) }

    private func fades(_ when: (from: Double, to: Double)) -> Animation {
      .easeOut(duration: when.to - when.from).delay(when.from)
    }
  }

  /// One movement for all that changes on a page that stays. What the page only measures once it's laid
  /// out, such as where its list begins, moves with the rest and not after it.
  @MainActor final class Rearranging {
    private var motion: Animation?
    private var until = 0.0

    func begin(_ motion: Animation?, for seconds: Double, at now: Double, _ change: () -> Void) {
      (self.motion, until) = (motion, now + seconds)
      withAnimation(motion, change)
    }

    /// A page that arrives is measured as it is.
    func end() { until = 0 }

    func follow(at now: Double, _ change: () -> Void) {
      withAnimation(now < until ? motion : nil, change)
    }
  }

  /// How far a finger has dragged a page. Only what moves reads it, so the pages aren't worked out again
  /// at every step of the finger. A page that leaves in another way keeps it, and the next one starts
  /// from none.
  @MainActor @Observable final class Drag {
    var page = Dragged()
    /// How it moves once it's let go. Nil under a finger, which it follows at once.
    var slides: Animation?
    /// Where the finger is while the page beside is being put there. Nil once both follow it.
    @ObservationIgnored private var waiting: Double?

    /// The page beside has just been put there. Moved before it had been drawn, it was a step off the other
    /// for a picture or two, with a gap between them.
    func waits() { waiting = 0 }

    func follow(_ finger: Double) {
      if waiting == nil { page.follow(finger) } else { waiting = finger }
    }

    func goes() {
      if let waiting { page.follow(waiting) }
      waiting = nil
    }
  }

  /// The page under the finger, and the one it uncovers beside it: one number moves both.
  struct FollowsFinger: ViewModifier {
    /// Nil where it stays, whichever page it is.
    let drag: Drag?
    let isBeside: Bool
    let width: Double

    func body(content: Content) -> some View {
      // On whole points: words drawn between two of them keep that place, up to half a point to the side,
      // also once the page stands still.
      let across = ((drag?.page.across ?? 0) - (isBeside ? width : 0)).rounded()
      // Said right here: a page's transition brings its own animation for all that's in the page.
      content.animation(drag?.slides) {
        $0.modifier(Across(points: across).ignoredByLayout())
      }
    }
  }

  /// The height the view stands at, for every picture on show. The one that goes follows it too, so two
  /// views are never seen at two heights. Nil where there's no view.
  @MainActor @Observable final class Stand {
    /// Said again for every page: the next one goes on from it.
    struct Place: Equatable {
      let land: Double?
      let visit: Int
    }

    /// Where its land meets its sky.
    var land: Double?
    /// The same, for who has to know without being told of each change.
    @ObservationIgnored var stood: Double?
  }

  struct StandsWithTheOthers: ViewModifier {
    let stand: Stand?
    /// Where its land is as it's drawn.
    let land: Double

    func body(content: Content) -> some View {
      content.modifier(Standing(at: stand?.land ?? land, land: land))
    }
  }

  /// Only where it stands is animated. What's drawn is the new page's at once: with the way between the two
  /// animated, the view jumped to its new place and slid back first.
  private struct Standing: GeometryEffect {
    var at: Double
    let land: Double
    var animatableData: Double {
      get { at }
      set { at = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
      ProjectionTransform(CGAffineTransform(translationX: 0, y: at - land))
    }
  }

  private struct Passing: ViewModifier {
    /// In widths of its own.
    var across = 0.0
    var opacity = 1.0
    var scale = 1.0
    var isLeaving = false

    func body(content: Content) -> some View {
      // It fades as one, or what a page's foot covers is seen through it.
      content.modifier(Across(share: across).ignoredByLayout())
        .modifier(Scaled(scale: scale).ignoredByLayout())
        .compositingGroup()
        .opacity(opacity)
        .allowsHitTesting(!isLeaving)
    }
  }

  /// To the side, in widths of its own and in points. Whatever slides with something else goes by this and
  /// never by `offset`: iPhone may play that one by itself, so when the app stood still for a moment one
  /// page came and the other waited. The page is laid out as if it stood in its place: iPhone puts words on
  /// whole pixels where they are as they're drawn, and there they'd stay, to the side of their place.
  private struct Across: GeometryEffect {
    var share = 0.0
    var points = 0.0
    var animatableData: AnimatablePair<Double, Double> {
      get { AnimatablePair(share, points) }
      set { (share, points) = (newValue.first, newValue.second) }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
      ProjectionTransform(CGAffineTransform(translationX: share * size.width + points, y: 0))
    }
  }

  /// Around its middle. Laid out in its place too.
  private struct Scaled: GeometryEffect {
    var scale: Double
    var animatableData: Double {
      get { scale }
      set { scale = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
      let (x, y) = (size.width / 2, size.height / 2)
      return ProjectionTransform(
        CGAffineTransform(translationX: x, y: y).scaledBy(x: scale, y: scale)
          .translatedBy(x: -x, y: -y))
    }
  }
#endif
