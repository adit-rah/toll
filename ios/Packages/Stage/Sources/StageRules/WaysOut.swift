import Foundation
import Promises

/// Calls, texts and links go ahead whatever becomes of the steps before them, such as asking for apps
/// to be unlocked: a lock that's slow or doesn't answer never stands between someone and a call.
@MainActor public enum WaysOut {
  /// Long enough for the lock to open apps first, as it nearly always does.
  public static let patience: TimeInterval = 0.5

  /// Carries out the step at `index`. One with a way out after it is waited for no longer than
  /// `patience`, and goes on by itself.
  public static func carryOut(
    _ steps: [PageStep], at index: Int, patience: TimeInterval = patience,
    by host: @escaping @MainActor (PageStep) async -> PageInput?
  ) async -> PageInput? {
    let step = steps[index]
    guard case .send = step, steps[(index + 1)...].contains(where: isOne) else {
      return await host(step)
    }
    await withCheckedContinuation { waiting in
      let once = Once(waiting)
      Task {
        _ = await host(step)
        once.resume()
      }
      Task {
        try? await Task.sleep(for: .seconds(patience))
        once.resume()
      }
    }
    return nil
  }

  private static func isOne(_ step: PageStep) -> Bool {
    switch step {
    case .call, .text, .openLink: true
    case .send, .go, .back, .close, .ask, .chooseApps, .share, .fade, .listen, .stopListening: false
    }
  }

  @MainActor private final class Once {
    private var waiting: CheckedContinuation<Void, Never>?
    init(_ waiting: CheckedContinuation<Void, Never>) { self.waiting = waiting }
    func resume() {
      waiting?.resume()
      waiting = nil
    }
  }
}
