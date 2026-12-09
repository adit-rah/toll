#if DEBUG
  import Foundation
  import TollCore

  /// D142's editor note: an Evening block, 9:00 pm to 11:30 pm, runs into the night's lock, and two
  /// of its apps are also the night's. Renders have no app tokens, so the scenario says how many.
  extension DemoScenario {
    var sharedApps: Int? { self == .blockEditShared ? 2 : nil }
  }

  extension DemoFixture {
    static let evening = BlockID("evening")

    mutating func shared(_ scenario: DemoScenario) {
      guard scenario == .blockEditShared else { return }
      state.blocks.append(
        Block(
          id: Self.evening, name: "Evening", kind: .other, place: nil,
          schedule: .everyDay(
            TimeWindow(start: ClockTime(hour: 21), end: ClockTime(hour: 23, minute: 30))),
          apps: nil, appCount: 3))
    }
  }
#endif
