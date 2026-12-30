import Promises

/// The steps of one tap in the order they're done. Commands that follow each other are one change to
/// whoever asked for it, so they go out together and the page is read once for all of them.
public enum Walk {
  public static func parts(of steps: [PageStep]) -> [Range<Int>] {
    var parts: [Range<Int>] = []
    for (index, step) in steps.enumerated() {
      if case .send = step, let last = parts.last, case .send = steps[last.lowerBound] {
        parts[parts.count - 1] = last.lowerBound..<(index + 1)
      } else {
        parts.append(index..<(index + 1))
      }
    }
    return parts
  }
}

extension [PageStep] {
  /// Whether a second one would be another purchase, another note to a friend, another of iPhone's own
  /// pages, or the lock asked again while it's at it. Anything else can be done twice with no harm.
  public var isOnce: Bool { contains(where: \.isOnce) }
}

extension PageStep {
  fileprivate var isOnce: Bool {
    switch self {
    case .send(.window(.buy)), .send(.window(.choseFree)), .send(.window(.restore)): true
    case .send(.friends): true
    // What a page keeps for itself can be kept twice. Asking the lock to try again is work.
    case .send(.own(let command)): command.part == "app"
    case .send(.lock(let command)):
      switch command {
      // Whoever wants out may tap as often as they like.
      case .unlock, .unlockForHelp, .imUp: false
      default: true
      }
    case .ask, .chooseApps, .share, .listen, .stopListening: true
    case .send, .call, .text, .openLink, .go, .back, .close, .fade: false
    }
  }
}
