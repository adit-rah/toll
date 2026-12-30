import Foundation
import Pages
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
    await carryOut(steps, index..<(index + 1), patience: patience) { steps in
      var answers: [PageInput] = []
      for step in steps { if let answer = await host(step) { answers.append(answer) } }
      return answers
    }.first
  }

  /// The same for those of `Walk.parts` that go together.
  public static func carryOut(
    _ steps: [PageStep], _ part: Range<Int>, patience: TimeInterval = patience,
    by host: @escaping @MainActor ([PageStep]) async -> [PageInput]
  ) async -> [PageInput] {
    let now = Array(steps[part])
    guard case .send = now.first, steps[part.upperBound...].contains(where: isOne) else {
      return await host(now)
    }
    await withCheckedContinuation { waiting in
      let once = Once(waiting)
      Task {
        _ = await host(now)
        once.resume()
      }
      Task {
        try? await Task.sleep(for: .seconds(patience))
        once.resume()
      }
    }
    return []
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
