import Foundation
import Promises

extension Recipe {
  static let faults = [cannotLockLine]

  static let cannotLockLine = Recipe(
    "cannot-lock-line", [.line], rank: .broken, about: [.lockFault], off: .onlyiPhone,
    opens: PageID("fix"), shows: { $0.fault == nil ? nil : $0.forNow },
    words: { context in
      (context.words.cannotLock, context.fault == .appsGone ? context.words.chooseApps : nil)
    },
    buttons: { context in
      context.fault == .accessOff ? [.open(context.words.turnAccessOn, "fix")] : []
    })
}

extension Context {
  /// Why it can't lock, if it was working and now can't.
  var fault: LockState.Fault? {
    switch lock.state {
    case .broken(let fault): fault
    case .notSetUp(.access): .accessOff
    default: nil
    }
  }
}
