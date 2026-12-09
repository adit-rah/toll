#if DEBUG
  import Foundation
  import TollCore

  /// D140's scenarios: the night's apps with a category and two apps kept open, Settings' sheet of
  /// what stays open, and the breathing page without sound.
  extension DemoScenario {
    /// The night keeps two apps open inside its category.
    var keepsOpen: Bool { self == .blockNightApps || self == .settingsStaysOpen }
  }

  extension DemoFixture {
    mutating func gaps(_ scenario: DemoScenario) {
      if scenario.keepsOpen, let night = state.blocks.firstIndex(where: \.isSleep) {
        state.blocks[night].categoryCount = 1
        state.blocks[night].appCount = 2
        state.blocks[night].keptOpenCount = 2
        state.blocks[night].keptOpen = Data([1])
      }
      if scenario == .beforeBedBreatheSilent { state.helpers.silent = true }
    }
  }
#endif
