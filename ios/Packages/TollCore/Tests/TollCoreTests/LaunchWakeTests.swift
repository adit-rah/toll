import Testing

@testable import TollCore

/// The foreground straight after a launch doesn't wake the engine a second time (D158); one later,
/// or after a launch in the background long before, does.
struct LaunchWakeTests {
  @Test func onlyRightAfterTheLaunch() {
    #expect(LaunchWake.repeats(secondsSinceLaunch: 0.4, launchRead: true))
    #expect(LaunchWake.repeats(secondsSinceLaunch: 0, launchRead: true))
    #expect(!LaunchWake.repeats(secondsSinceLaunch: 5, launchRead: true))
    #expect(!LaunchWake.repeats(secondsSinceLaunch: 3600, launchRead: true))
  }

  /// No launch to repeat: every foreground after the first, which has used it up.
  @Test func notWithoutALaunch() {
    #expect(!LaunchWake.repeats(secondsSinceLaunch: nil, launchRead: true))
  }

  /// Launched in the background before the first unlock: the state file couldn't be read, so the
  /// launch's wake did nothing and the foreground's must run, even a moment later.
  @Test func notWhenTheLaunchDidntRead() {
    #expect(!LaunchWake.repeats(secondsSinceLaunch: 0.4, launchRead: false))
  }

  @Test func notWhenTheClockWentBack() {
    #expect(!LaunchWake.repeats(secondsSinceLaunch: -2, launchRead: true))
  }

  @Test func theWindowIsTheConfigs() {
    var config = TollConfig.defaults
    config.clock.launchRepeatSeconds = 1
    #expect(!LaunchWake.repeats(secondsSinceLaunch: 2, launchRead: true, config: config))
    #expect(LaunchWake.repeats(secondsSinceLaunch: 0.5, launchRead: true, config: config))
  }
}
