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
    func transition(goes: Double) -> AnyTransition {
      var (comes, leaves) = (Passing(), Passing(isLeaving: true))
      var (coming, leaving) = (
        Animation.easeOut(duration: seconds - wordsLeave).delay(wordsLeave),
        Animation.easeOut(duration: wordsLeave)
      )
      switch shape {
      case .system: (coming, leaving) = (.linear(duration: 0), .linear(duration: 0))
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
    /// For the page a finger uncovers, which is moved by that. The same kind as the others.
    @MainActor static var still: AnyTransition {
      Movement.iPhonesOwn.motion(MoveSettings()).transition(goes: 0)
    }
  }

  extension Leaving {
    /// How the words of the page go, and those of the next come.
    var words: AnyTransition { motion.transition(goes: goes) }

    /// How its picture goes. Dragged off by a finger it goes to the side with the words, or else it fades
    /// off the next one, which is there at once.
    var picture: AnyTransition {
      if dragged != nil { return words }
      return .asymmetric(
        // Of the same kind as the words', or iPhone would keep it once the page is dragged off.
        insertion: .modifier(active: Passing(), identity: Passing()).animation(pictureGoes),
        removal: .modifier(active: Passing(opacity: 0, isLeaving: true), identity: Passing())
          .animation(pictureGoes))
    }

    /// An old picture fading off another is seen as two windows. So it goes with the old words, or as
    /// fast as they do once the new one is there to be seen.
    private var pictureGoes: Animation {
      .easeOut(duration: motion.wordsLeave).delay(toView ? StageNumbers.pictureWaits : 0)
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

  /// How far a finger has dragged the page on show. Only what moves reads it, so the pages aren't worked
  /// out again at every step of the finger. Each drag that leaves a page has its own: the page that goes
  /// keeps it, and the next page starts from none.
  @MainActor @Observable final class Drag {
    var page = Dragged()
    /// How it moves once it's let go. Nil under a finger, which it follows at once.
    var slides: Animation?
  }

  /// The page under the finger, and the one it uncovers beside it: one number moves both.
  struct FollowsFinger: ViewModifier {
    /// Nil where it stays, whichever page it is.
    let drag: Drag?
    let isUnder: Bool
    let width: Double

    func body(content: Content) -> some View {
      // Said right here: a page's transition brings its own animation for all that's in the page, and the
      // one that came jumped to its place while the other slid off.
      content.animation(drag?.slides) {
        $0.modifier(Across(points: (drag?.page.across ?? 0) - (isUnder ? width : 0)))
      }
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
      content.modifier(Across(share: across)).scaleEffect(scale).compositingGroup()
        .opacity(opacity)
        .allowsHitTesting(!isLeaving)
    }
  }

  /// To the side, in widths of its own and in points. Whatever slides with something else goes by this and
  /// never by `offset`: iPhone may play that one by itself, so when the app stood still for a moment one
  /// page came and the other waited.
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
#endif
