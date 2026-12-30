#if canImport(SwiftUI)
  import StageRules
  import SwiftUI

  #if canImport(UIKit)
    import UIKit
    import UIKit.UIGestureRecognizerSubclass

    /// Tells where and when each finger comes down, and takes no part in what it does: it has given up
    /// before any button or list has begun.
    private struct FingerWatch: UIGestureRecognizerRepresentable {
      let cameDown: (CGPoint, TimeInterval) -> Void

      /// Spelled out, because the stage has a `Context` of its own.
      typealias Here = UIGestureRecognizerRepresentableContext<FingerWatch>

      func makeUIGestureRecognizer(context: Here) -> Watcher { Watcher() }

      func updateUIGestureRecognizer(_ watcher: Watcher, context: Here) {
        watcher.cameDown = cameDown
      }

      final class Watcher: UIGestureRecognizer {
        var cameDown: (CGPoint, TimeInterval) -> Void = { _, _ in }

        override init(target: Any?, action: Selector?) {
          super.init(target: target, action: action)
          cancelsTouchesInView = false
          delaysTouchesEnded = false
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
          if let touch = touches.first {
            cameDown(touch.location(in: view?.window), touch.timestamp)
          }
          state = .failed
        }
      }
    }
  #endif

  extension View {
    /// In the window's points, and in seconds since the phone started.
    @ViewBuilder func watchesFinger(_ cameDown: @escaping (CGPoint, TimeInterval) -> Void)
      -> some View
    {
      #if canImport(UIKit)
        gesture(FingerWatch(cameDown: cameDown))
      #else
        self
      #endif
    }
  }
#endif
