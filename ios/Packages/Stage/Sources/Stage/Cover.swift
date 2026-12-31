#if canImport(SwiftUI)
  import SwiftUI

  #if canImport(UIKit)
    import UIKit
  #elseif canImport(AppKit)
    import AppKit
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
    #elseif canImport(AppKit)
      fileprivate weak var view: NSView?

      var isUp: Bool { view?.window?.attachedSheet != nil }
    #endif
  }

  /// Lies behind the pages, and tells the cover where they are.
  #if canImport(UIKit)
    struct UnderCover: UIViewRepresentable {
      let cover: Cover

      func makeUIView(context: UIViewRepresentableContext<UnderCover>) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        cover.view = view
        return view
      }

      func updateUIView(_ view: UIView, context: UIViewRepresentableContext<UnderCover>) {}
    }
  #elseif canImport(AppKit)
    struct UnderCover: NSViewRepresentable {
      let cover: Cover

      func makeNSView(context: NSViewRepresentableContext<UnderCover>) -> NSView {
        let view = NSView()
        cover.view = view
        return view
      }

      func updateNSView(_ view: NSView, context: NSViewRepresentableContext<UnderCover>) {}
    }
  #endif
#endif
