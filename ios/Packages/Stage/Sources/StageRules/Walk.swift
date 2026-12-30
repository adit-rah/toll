import Pages
import Promises

/// The steps of one tap in the order they're done. Commands that follow each other are one change to
/// whoever asked for it, so they go out together and the page is read once for all of them. Pages that
/// follow each other are one turn, to the last of them.
public enum Walk {
  public static func parts(of steps: [PageStep]) -> [Range<Int>] {
    var parts: [Range<Int>] = []
    for (index, step) in steps.enumerated() {
      if let last = parts.last, step.goes(with: steps[last.lowerBound]) {
        parts[parts.count - 1] = last.lowerBound..<(index + 1)
      } else {
        parts.append(index..<(index + 1))
      }
    }
    return parts
  }

  /// Carries them out. `turns` counts the pages turned so far, by anyone: once it's another than the
  /// tap left it at, someone has gone elsewhere, and a late step or answer mustn't pull them back.
  /// True when something was done since the last page of its own was turned to, so that whichever page
  /// is on show by then has to be read again.
  @discardableResult @MainActor public static func carryOut(
    _ steps: [PageStep], turns: () -> Int, turn: ([PageStep]) -> Void, hear: (PageInput) -> Void,
    by host: @escaping @MainActor ([PageStep]) async -> [PageInput]
  ) async -> Bool {
    var mine = turns()
    var isBehind = false
    for part in parts(of: steps) {
      if steps[part.lowerBound].onlyShows {
        guard turns() == mine else { continue }
        turn(Array(steps[part]))
        mine = turns()
        isBehind = false
      } else {
        let answers = await WaysOut.carryOut(steps, part, by: host)
        for answer in answers where turns() == mine { hear(answer) }
        isBehind = true
      }
    }
    return isBehind
  }
}

extension [PageStep] {
  /// Whether a second one would be another purchase, another note to a friend, another of iPhone's own
  /// pages, or the lock asked again while it's at it. Anything else can be done twice with no harm.
  public var isOnce: Bool { contains(where: \.isOnce) }
}

extension PageStep {
  fileprivate func goes(with first: PageStep) -> Bool {
    switch (first, self) {
    case (.send, .send): true
    case (.go, .go), (.go, .back), (.go, .close), (.back, .go), (.back, .back), (.back, .close),
      (.close, .go), (.close, .back), (.close, .close):
      true
    default: false
    }
  }

  /// Answered by a server or the App Store and not by this iPhone, so nobody can say when.
  var isElsewhere: Bool {
    guard case .send(let command) = self else { return false }
    switch command {
    case .window(.buy), .window(.choseFree), .window(.restore): return true
    case .friends(.begin), .friends(.startFresh), .friends(.useHere), .friends(.turnOff),
      .friends(.invite):
      return true
    default: return false
    }
  }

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
