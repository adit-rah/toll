#if canImport(SwiftUI)
  import StageRules
  import SwiftUI

  #if canImport(UIKit)
    import UIKit

    /// Tells a drag back from a tap and a scroll before either is under way. iPhone's own recognizer,
    /// because once it begins, the button or list under the finger lets go.
    struct DragBack: UIGestureRecognizerRepresentable {
      let enabled: Bool
      let began: () -> Void
      let moved: (BackDrag) -> Void
      /// Nil when iPhone took the finger away.
      let ended: (BackDrag?) -> Void

      /// Spelled out, because the stage has a `Context` of its own.
      typealias Here = UIGestureRecognizerRepresentableContext<DragBack>

      func makeCoordinator(converter: CoordinateSpaceConverter) -> Judge { Judge() }

      func makeUIGestureRecognizer(context: Here) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        pan.isEnabled = enabled
        return pan
      }

      func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Here) {
        // Turning it off in the middle of a drag would end the drag, so only a change is passed on.
        if pan.isEnabled != enabled { pan.isEnabled = enabled }
      }

      func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Here) {
        switch pan.state {
        case .began:
          began()
          moved(pan.drag)
        case .changed: moved(pan.drag)
        case .ended: ended(pan.drag)
        case .cancelled, .failed: ended(nil)
        default: break
        }
      }

      @MainActor final class Judge: NSObject, UIGestureRecognizerDelegate {
        private var cameDown = CGPoint.zero

        func gestureRecognizer(
          _ pan: UIGestureRecognizer, shouldReceive touch: UITouch
        ) -> Bool {
          cameDown = touch.location(in: touch.window)
          return !Keeper.holds(touch)
        }

        /// Told by where the finger is. iPhone's own count leaves out the first points, so a slow finger
        /// hadn't moved yet, and its drag was a tap on the row under it.
        func gestureRecognizerShouldBegin(_ pan: UIGestureRecognizer) -> Bool {
          let point = pan.location(in: pan.view?.window)
          return BackDrag(across: point.x - cameDown.x, down: point.y - cameDown.y).begins
        }

        /// A list waits the few points it takes to tell, so it never moves under a drag back.
        func gestureRecognizer(
          _ pan: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
          other is UIPanGestureRecognizer && other.view is UIScrollView
        }
      }
    }

    extension UIPanGestureRecognizer {
      fileprivate var drag: BackDrag {
        let (gone, speed) = (translation(in: view?.window), velocity(in: view?.window))
        return BackDrag(across: gone.x, down: gone.y, speed: speed.x)
      }
    }

    /// Lies behind a part whose drags are its own, so a finger coming down there can be told apart.
    private struct Keeper: UIViewRepresentable {
      static let all = NSHashTable<UIView>.weakObjects()

      static func holds(_ touch: UITouch) -> Bool {
        all.allObjects.contains { view in
          view.window != nil && view.window == touch.window
            && view.bounds.contains(touch.location(in: view))
        }
      }

      func makeUIView(context: UIViewRepresentableContext<Keeper>) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        Self.all.add(view)
        return view
      }

      func updateUIView(_ view: UIView, context: UIViewRepresentableContext<Keeper>) {}
    }
  #endif

  extension View {
    /// Drags that start on this are its own, and never leave the page.
    @ViewBuilder func keepsDrags(_ keeps: Bool = true) -> some View {
      #if canImport(UIKit)
        background { if keeps { Keeper() } }
      #else
        self
      #endif
    }

    /// A drag to the right, and VoiceOver's scrub.
    func leaves(
      _ enabled: Bool, began: @escaping () -> Void, moved: @escaping (BackDrag) -> Void,
      ended: @escaping (BackDrag?) -> Void, scrubbed: @escaping () -> Void
    ) -> some View {
      let page = accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { if enabled { scrubbed() } }
      #if canImport(UIKit)
        return page.gesture(DragBack(enabled: enabled, began: began, moved: moved, ended: ended))
      #else
        return page
      #endif
    }
  }
#endif
