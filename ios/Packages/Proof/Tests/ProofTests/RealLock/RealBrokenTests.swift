import Testing

/// The same lives on a lock that's wrong in one way: the watch has to say which.
struct RealBrokenTests {
  @Test(arguments: [
    (Broken.opensBlamingTheFiles, ["opened early", "says a fault there isn't"]),
    (.opensSayingNothing, ["opened early"]),
    (.criesWolf, ["says a fault there isn't"]),
    (.staysQuiet, ["access off isn't said"]),
  ])
  func aBrokenLockIsCaught(broken: Broken, kinds: [String]) async {
    let found = await RealLockTests.run(0..<6, isBad: false, days: 30, broken: broken)
    for kind in kinds {
      #expect(
        found.contains { $0.hasPrefix("## \(kind)") },
        "\(broken): \(found.map { $0.prefix(80) })")
    }
  }
}
