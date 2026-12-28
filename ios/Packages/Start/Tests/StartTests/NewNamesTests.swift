import Start
import Testing

/// Whether the names iPhone now gives the chosen apps are worth telling the lock.
struct NewNamesTests {
  @Test func theSameNamesAreNotToldAgain() {
    #expect(!NewNames.areWorthTelling([Set([1, 2]), []], [Set([2, 1]), []]))
  }

  @Test func aNewNameIsTold() {
    #expect(NewNames.areWorthTelling([Set([1, 2]), []], [Set([1, 3]), []]))
  }

  /// Telling fewer would drop an app from the lock for good, without anyone having taken it off.
  @Test func fewerAppsAreNeverTold() {
    #expect(!NewNames.areWorthTelling([Set([1, 2]), [7]], [Set([3]), [7]]))
    #expect(!NewNames.areWorthTelling([Set([1]), [7]], [Set([1]), []]))
  }
}
