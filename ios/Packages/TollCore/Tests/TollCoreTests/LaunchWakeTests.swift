import Testing

@testable import TollCore

/// The foreground straight after a launch doesn't wake the engine a second time (D158); one later,
/// or after a launch in the background long before, does.
struct LaunchWakeTests {
  @Test func onlyRightAfterTheLaunch() {
    #expect(LaunchWake.repeats(secondsSinceLaunch: 0.4))
    #expect(LaunchWake.repeats(secondsSinceLaunch: 0))
    #expect(!LaunchWake.repeats(secondsSinceLaunch: 5))
    #expect(!LaunchWake.repeats(secondsSinceLaunch: 3600))
  }

  /// No launch to repeat: every foreground after the first, which has used it up.
  @Test func notWithoutALaunch() {
    #expect(!LaunchWake.repeats(secondsSinceLaunch: nil))
  }

  @Test func notWhenTheClockWentBack() {
    #expect(!LaunchWake.repeats(secondsSinceLaunch: -2))
  }

  @Test func theWindowIsTheConfigs() {
    var config = TollConfig.defaults
    config.clock.launchRepeatSeconds = 1
    #expect(!LaunchWake.repeats(secondsSinceLaunch: 2, config: config))
    #expect(LaunchWake.repeats(secondsSinceLaunch: 0.5, config: config))
  }
}
