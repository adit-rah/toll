#if os(iOS)
  import Start
  import UIKit

  /// The one way Apple's own sheets are shown: a list of apps, of contacts, or of where to send.
  @MainActor public enum AppleSheet {
    /// Shows one that answers, and takes the first answer only. Nil when iPhone couldn't show it,
    /// so that whoever asked is never left waiting.
    public static func ask<Answer: Sendable>(
      _ make: (_ answer: @escaping @MainActor (Answer?) -> Void) -> UIViewController
    ) async -> Answer? {
      guard let top = await whoeverIsOnTop() else { return nil }
      return await withCheckedContinuation { waiting in
        // "Done" tapped twice answers once: a second answer would stop the app.
        var isAnswered = false
        let answer: @MainActor (Answer?) -> Void = { value in
          guard !isAnswered else { return }
          isAnswered = true
          waiting.resume(returning: value)
        }
        let sheet = make(answer)
        top.present(sheet, animated: true)
        if sheet.presentingViewController == nil { answer(nil) }
      }
    }

    /// Shows one that has nothing to say back.
    public static func show(_ make: (_ over: UIView) -> UIViewController) async {
      guard let top = await whoeverIsOnTop() else { return }
      top.present(make(top.view), animated: true)
    }

    /// Nothing can be shown on a page that's still arriving or leaving, so that's waited for. Nil when
    /// it never ends: whoever asked can ask again, and nothing comes up unseen.
    private static func whoeverIsOnTop() async -> UIViewController? {
      var turn = SheetTurn()
      while true {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = scenes.compactMap { $0.keyWindow?.rootViewController }.first
        while let shown = top?.presentedViewController { top = shown }
        let isActive = scenes.contains { $0.activationState == .foregroundActive }
        let isFree =
          isActive && top.map { !$0.isBeingDismissed && !$0.isBeingPresented } ?? false
        switch turn.looked(isFree: isFree) {
        case .show: return top
        case .giveUp: return nil
        case .wait: try? await Task.sleep(for: .milliseconds(SheetTurn.pause))
        }
      }
    }
  }
#endif
