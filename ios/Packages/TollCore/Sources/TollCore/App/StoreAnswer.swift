import Foundation

/// What the App Store said when asked to buy (P-4). The StoreKit adapter only reports it; which page
/// the purchase sheet shows follows from it here.
public enum PurchaseOutcome: Sendable, Equatable {
  case purchased, cancelled, pending
  case problem(StoreProblem)
}

/// What kept a purchase or a restore from finishing, in StoreKit's own words where it gave any.
public struct StoreProblem: Error, Sendable, Equatable {
  public enum Stage: String, Codable, Sendable, CaseIterable {
    /// Asking for the product: nothing came back, or the request failed.
    case lookup
    /// The purchase couldn't reach the App Store.
    case network
    /// The App Store refused or couldn't finish the purchase.
    case purchase
    /// A transaction came back that couldn't be verified.
    case verification
    /// Asking the App Store for this Apple Account's purchases.
    case restore
  }

  public var stage: Stage
  /// StoreKit's description of its error; nil when the lookup returned no product at all.
  public var detail: String?

  public init(stage: Stage, detail: String? = nil) {
    self.stage = stage
    self.detail = detail
  }

  /// The App Store never gave the purchase: offline, or the purchase isn't set up in App Store
  /// Connect yet. Apple's payment sheet never showed, so advice about payment details is wrong
  /// here; only a purchase the App Store refused earns it.
  public var unanswered: Bool { stage == .lookup || stage == .network }

  /// A transaction came back that couldn't be verified (#202). The person may have been charged,
  /// so this is never told as "Nothing was charged"; restoring finds the purchase if there was one.
  public var unconfirmed: Bool { stage == .verification }
}

/// One line of the testing log about the App Store (removed before launch with the activity log).
public struct StoreNote: Sendable, Equatable {
  public var at: Date
  public var problem: StoreProblem

  public init(at: Date, problem: StoreProblem) {
    self.at = at
    self.problem = problem
  }
}

/// Settings' activity log: the transition log and the App Store's notes as one list.
public enum ActivityLine: Sendable, Equatable {
  case transition(Transition)
  case store(StoreNote)

  public var at: Date {
    switch self {
    case .transition(let line): line.at
    case .store(let note): note.at
    }
  }

  /// Both newest first, as each log reads; a note goes before a transition at the same instant.
  public static func merged(_ transitions: [Transition], _ notes: [StoreNote]) -> [ActivityLine] {
    var result: [ActivityLine] = []
    result.reserveCapacity(transitions.count + notes.count)
    var t = transitions[...]
    var n = notes[...]
    while let line = t.first, let note = n.first {
      if note.at >= line.at {
        result.append(.store(note))
        n = n.dropFirst()
      } else {
        result.append(.transition(line))
        t = t.dropFirst()
      }
    }
    result += t.map { .transition($0) } + n.map { .store($0) }
    return result
  }
}
