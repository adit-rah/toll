#if os(iOS)
  import UIKit

  /// Links and iPhone's own share sheet. What's shared goes where the person sends it, and nowhere else.
  @MainActor public final class PlainPhone: BarePhone {
    public init() {}

    public func open(_ link: URL) { UIApplication.shared.open(link) }

    public func share(_ lines: [String]) {
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      guard let root = scenes.compactMap({ $0.keyWindow?.rootViewController }).first,
        root.presentedViewController == nil
      else { return }
      let sheet = UIActivityViewController(
        activityItems: [lines.joined(separator: "\n")], applicationActivities: nil)
      sheet.popoverPresentationController?.sourceView = root.view
      root.present(sheet, animated: true)
    }
  }
#endif
