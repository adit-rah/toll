#if canImport(SwiftUI)
  import StageRules
  import SwiftUI

  /// What moves on a page that stays. Between pages it's `Motion`.
  extension Animation {
    /// A control under the finger.
    static let turns = easeInOut(duration: StageNumbers.turns)
    static let fades = easeInOut(duration: StageNumbers.fade)
    /// What a finger dragged and let go too soon.
    static let fallsBack = smooth(duration: StageNumbers.fade)
  }

  extension Motion {
    /// How the words and buttons of one page give way to the next. The picture is behind them and
    /// stays in sight. A tap on the way counts for the page that's coming. Always the same kind of
    /// transition, with other values: iPhone gives a view that's there no other kind, so a page that
    /// had come by a fade faded when it had to slide.
    func transition(back: Bool) -> AnyTransition {
      var (comes, goes) = (Passing(), Passing(isLeaving: true))
      var (coming, going) = (
        Animation.easeOut(duration: seconds - wordsLeave).delay(wordsLeave),
        Animation.easeOut(duration: wordsLeave)
      )
      switch shape {
      case .system: (coming, going) = (.linear(duration: 0), .linear(duration: 0))
      case .push:
        (comes.across, goes.across) = (back ? -1 : 1, back ? 1 : -1)
        (coming, going) = (slide, slide)
      case .open:
        (comes.scale, goes.scale, comes.opacity, goes.opacity) = (
          StageNumbers.opensFrom, StageNumbers.opensFrom, 0, 0
        )
      case .step, .tilt, .fade, .dim, .set, .rise: (comes.opacity, goes.opacity) = (0, 0)
      }
      return .asymmetric(
        insertion: .modifier(active: comes, identity: Passing()).animation(coming),
        removal: .modifier(active: goes, identity: Passing()).animation(going))
    }

    private var slide: Animation { .timingCurve(0.2, 0.8, 0.2, 1, duration: seconds) }

    /// It ends when it says it does. A spring creeps on for as long again, and the page still moves.
    var animation: Animation? {
      switch shape {
      case .system: nil
      case .push: slide
      default: .easeOut(duration: seconds)
      }
    }
  }

  extension Leaving {
    /// An old picture fading off another is seen as two windows. So it goes with the old words, or as
    /// fast as they do once the new one is there to be seen.
    var pictureGoes: Animation {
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

  private struct Passing: ViewModifier {
    /// In widths of its own.
    var across = 0.0
    var opacity = 1.0
    var scale = 1.0
    var isLeaving = false

    func body(content: Content) -> some View {
      content.modifier(Across(share: across)).scaleEffect(scale).opacity(opacity)
        .allowsHitTesting(!isLeaving)
    }
  }

  private struct Across: GeometryEffect {
    var share: Double
    var animatableData: Double {
      get { share }
      set { share = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
      ProjectionTransform(CGAffineTransform(translationX: share * size.width, y: 0))
    }
  }
#endif
