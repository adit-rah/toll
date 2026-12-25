import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D134: the brightness Dawn hands the screen back at, on leaving, Done, the morning's end, and as
/// Dusk is about to leave the front.
struct DawnHandBackTests {
  /// Leaving at 3 am isn't a flash of the daytime brightness saved at bed.
  @Test func inTheDarkPartItIsDim() {
    let night = DawnLight.at(date(2026, 11, 18, 3), end: date(2026, 11, 18, 7)).phase
    #expect(night == .dark)
    #expect(DawnLight.handBack(night, personal: 0.8) == 0.1)
    // Someone who keeps it dimmer than that keeps their own.
    #expect(DawnLight.handBack(night, personal: 0.05) == 0.05)
  }

  @Test func fromTheRiseOnItIsThePersons() {
    let end = date(2026, 11, 18, 7)
    for minute in [(6, 31), (6, 59), (7, 0), (7, 29), (7, 30)] {
      let phase = DawnLight.at(date(2026, 11, 18, minute.0, minute.1), end: end).phase
      #expect(phase != .dark)
      #expect(DawnLight.handBack(phase, personal: 0.8) == 0.8)
    }
  }

  @Test func theDimLevelIsATunable() {
    var config = TollConfig.defaults.dawn
    #expect(config.leaveBrightness == 0.1)
    config.leaveBrightness = 0.25
    #expect(DawnLight.handBack(.dark, personal: 0.8, config: config) == 0.25)
  }
}
