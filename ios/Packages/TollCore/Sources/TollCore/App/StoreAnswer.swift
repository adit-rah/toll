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

/// How the App Store's sync of this Apple Account's purchases went, as the StoreKit adapter saw it.
public enum StoreSync: Sendable, Equatable {
  case answered
  /// The person closed the App Store's sign-in.
  case cancelled
  case failed(StoreProblem)
}

/// What a restore found (P-4, #201). The adapter reports the sync and what the phone holds; which
/// page follows is decided here.
public enum RestoreOutcome: Sendable, Equatable {
  case restored
  /// The App Store answered, and this Apple Account hasn't bought it.
  case nothingFound
  /// Nothing changes, as when Apple's payment sheet is closed.
  case cancelled
  /// The App Store's answer never came, and the phone holds no purchase. Only an answer can say
  /// there is none, so this never reads as "No purchase found".
  case unanswered

  /// A purchase the phone already holds counts even when the sync failed.
  public init(found: Bool, sync: StoreSync) {
    if found {
      self = .restored
      return
    }
    switch sync {
    case .answered: self = .nothingFound
    case .cancelled: self = .cancelled
    case .failed: self = .unanswered
    }
  }
}

extension PurchaseOutcome {
  /// Plays the success haptic (design §2.5, D157): only a purchase the App Store confirmed, never
  /// one waiting for Ask to Buy, closed, refused or unanswered.
  public var succeeded: Bool { self == .purchased }
}

extension RestoreOutcome {
  /// Plays the success haptic (D157): only a purchase found, never "No purchase found" or no answer.
  public var succeeded: Bool { self == .restored }
}

/// The page a purchase or a restore lands on (D122), for either way to pay (D163). The purchase
/// sheet shows each over its offer, from Welcome's "Buy it now" too, before setup goes on (D133).
public enum PurchasePage: Sendable, Equatable, Hashable {
  /// Bought or restored: something appears, instead of the sheet just closing (#77).
  case purchased
  /// Ask to Buy: waiting for someone in the family group.
  case pending
  /// The App Store refused the purchase.
  case failed
  /// The App Store gave no purchase to buy (`StoreProblem.unanswered`).
  case unanswered
  /// A transaction that couldn't be verified (`StoreProblem.unconfirmed`, #202).
  case unconfirmed
  /// The App Store answered a restore: none.
  case nothingToRestore
  /// A restore the App Store didn't answer (#201).
  case restoreUnanswered

  /// Nil when the person closed Apple's sheet: nothing changes.
  public init?(_ outcome: PurchaseOutcome) {
    switch outcome {
    case .purchased: self = .purchased
    case .cancelled: return nil
    case .pending: self = .pending
    case .problem(let problem):
      self = problem.unanswered ? .unanswered : problem.unconfirmed ? .unconfirmed : .failed
    }
  }

  /// Nil when the person closed the App Store's sign-in: nothing changes.
  public init?(_ outcome: RestoreOutcome) {
    switch outcome {
    case .restored: self = .purchased
    case .nothingFound: self = .nothingToRestore
    case .unanswered: self = .restoreUnanswered
    case .cancelled: return nil
    }
  }

  /// Welcome's "Buy it now" (D133): bought or closed, setup goes on as before (#144); anything
  /// else is said first, over Welcome, so a purchase that didn't go through isn't taken for one
  /// that did.
  public static func welcome(_ outcome: PurchaseOutcome) -> PurchasePage? {
    guard let page = PurchasePage(outcome), page != .purchased else { return nil }
    return page
  }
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
