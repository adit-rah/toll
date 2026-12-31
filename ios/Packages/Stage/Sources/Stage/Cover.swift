#if canImport(SwiftUI)
  import SwiftUI

  #if canImport(UIKit)
    import UIKit
  #endif

  /// Whether something is over the pages: iPhone's list of apps or contacts, the share sheet, or a sheet
  /// of our own. All of them stand on whoever holds the stage, so nobody has to say that one is up.
  @MainActor final class Cover {
    #if canImport(UIKit)
      fileprivate weak var view: UIView?

      var isUp: Bool {
        var next: UIResponder? = view
        while let here = next, !(here is UIViewController) { next = here.next }
        return (next as? UIViewController)?.presentedViewController != nil
      }
    #else
      let isUp = false
    #endif
  }

  extension View {
    /// Tells the cover where the pages are.
    @ViewBuilder func isUnder(_ cover: Cover) -> some View {
      #if canImport(UIKit)
        background { Place(cover: cover) }
      #else
        self
      #endif
    }
  }

  #if canImport(UIKit)
    private struct Place: UIViewRepresentable {
      let cover: Cover

      func makeUIView(context: UIViewRepresentableContext<Place>) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
      }

      func updateUIView(_ view: UIView, context: UIViewRepresentableContext<Place>) {
        cover.view = view
      }
    }
  #endif
#endif
