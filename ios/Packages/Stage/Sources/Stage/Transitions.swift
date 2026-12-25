#if canImport(SwiftUI)
  import StageRules
  import SwiftUI

  extension Motion {
    /// How the words and buttons of one page give way to the next. The picture is behind them and
    /// stays in sight.
    func transition(back: Bool) -> AnyTransition {
      let whole = Animation.easeInOut(duration: seconds)
      switch shape {
      case .system: return .identity
      case .fade, .dim, .set, .rise: return .opacity.animation(whole)
      case .step:
        return .asymmetric(
          insertion: .opacity.animation(.easeIn(duration: seconds / 2).delay(seconds / 2)),
          removal: .opacity.animation(.easeOut(duration: seconds / 2)))
      case .tilt:
        // The new words arrive once the picture has settled.
        return .asymmetric(
          insertion: .opacity.animation(.easeIn(duration: 0.2).delay(seconds)),
          removal: .opacity.animation(.easeOut(duration: 0.15)))
      case .push:
        return .asymmetric(
          insertion: .move(edge: back ? .leading : .trailing),
          removal: .move(edge: back ? .trailing : .leading))
      case .open: return .scale(scale: 0.92).combined(with: .opacity).animation(whole)
      }
    }

    var animation: Animation? {
      shape == .system ? nil : .smooth(duration: seconds)
    }
  }
#endif
