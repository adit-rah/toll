import Lock
import Testing

struct OtherTimersTests {
  @Test(arguments: ["phonetest.lock", "phonetest.probe"])
  func aTestTimerIsNotTheLocks(_ name: String) {
    #expect(OtherTimers.owns(name))
  }

  @Test(arguments: ["w.2230-0700", "s.2230-0700", "door", "hold", "sleep.window", "phonetest"])
  func theRestAreTheLocksToStop(_ name: String) {
    #expect(!OtherTimers.owns(name))
  }
}
