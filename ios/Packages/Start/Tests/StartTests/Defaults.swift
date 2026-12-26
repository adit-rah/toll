import Foundation
import Promises

@testable import Start

/// For test phones that don't care about these. The real one has to say what it does.
extension StartingPhone {
  func openEverything() async {}
  func readAgain() async {}
  func saveWhatWaits() async {}
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {}
}
