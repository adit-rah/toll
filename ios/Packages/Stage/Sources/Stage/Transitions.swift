#if canImport(SwiftUI)
  import StageRules
  import SwiftUI

  extension Motion {
    /// How the words and buttons of one page give way to the next. The picture is behind them and
    /// stays in sight. A tap on the way counts for the page that's coming.
    func transition(back: Bool) -> AnyTransition {
      let leaves = AnyTransition.modifier(active: Leaves(isLeaving: true), identity: Leaves())
      return .asymmetric(
        insertion: moves(back: back), removal: moves(back: back).combined(with: leaves))
    }

    private func moves(back: Bool) -> AnyTransition {
      let whole = Animation.easeInOut(duration: seconds)
      switch shape {
      case .system: return .identity
      case .fade, .dim, .set, .rise: return .opacity.animation(whole)
      case .step, .tilt:
        // One after the other, so that no words lie over others.
        let leaves = seconds * StageNumbers.wordsLeave
        return .asymmetric(
          insertion: .opacity.animation(.easeOut(duration: seconds - leaves).delay(leaves)),
          removal: .opacity.animation(.easeOut(duration: leaves)))
      case .push:
        return .asymmetric(
          insertion: .move(edge: back ? .leading : .trailing),
          removal: .move(edge: back ? .trailing : .leading))
      case .open: return .scale(scale: 0.92).combined(with: .opacity).animation(whole)
      }
    }

    /// It ends when it says it does. A spring creeps on for as long again, and the page still moves.
    var animation: Animation? {
      switch shape {
      case .system: nil
      case .push: .timingCurve(0.2, 0.8, 0.2, 1, duration: seconds)
      default: .easeOut(duration: seconds)
      }
    }
  }

  private struct Leaves: ViewModifier {
    var isLeaving = false

    func body(content: Content) -> some View { content.allowsHitTesting(!isLeaving) }
  }
#endif
