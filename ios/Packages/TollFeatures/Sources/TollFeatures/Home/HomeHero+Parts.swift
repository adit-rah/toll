import SwiftUI
import TollCore
import TollUI

/// The state's glyph, its time and its line, by the hero (design §2.6, D105).
extension HomeHero {
  var state: (symbol: TollSymbol, tone: StateLine.Tone) {
    switch hero {
    case .tonight: (.later, .neutral)
    case .blocked: (.blocked, .accent)
    case .paused: (.unlock, .neutral)
    case .away: (.away, .neutral)
    case .off, .turnedOff: (.off, .neutral)
    case .screenTimeOff: (.broken, .warn)
    case .noBlocks: (.sleep, .neutral)
    }
  }

  var offSymbol: TollSymbol? {
    switch hero {
    case .off, .turnedOff: .off
    case .screenTimeOff: .broken
    default: nil
    }
  }

  /// Where the night runs, before the line: home or anywhere before it starts; while locked, only
  /// home, since the line then says "You're home". Away and paused keep their lines bare, so the
  /// words stay where they were (D105).
  var placeSymbol: TollSymbol? {
    switch hero {
    case .tonight: place.map { $0 == .home ? .home : .anywhere }
    case .blocked: place == .home ? .home : nil
    default: nil
    }
  }

  var time: Date? {
    switch hero {
    case .tonight(let start, _): start
    case .blocked(let until, _): until
    case .paused(let until, _): until
    case .away(let end): end
    case .off, .turnedOff, .screenTimeOff, .noBlocks: nil
    }
  }

  var detail: String {
    switch hero {
    case .tonight(_, let detail), .blocked(_, let detail): detail
    case .paused(_, let nightEnd): Copy.Home.thenLockedUntil(Copy.time(nightEnd))
    case .away: Copy.Home.locksWhenHome
    case .off(.freeNights(let today)): today ? Copy.Home.trialEndedToday : Copy.Home.trialEnded
    case .off(.monthly(let today)): today ? Copy.Plans.offEndedToday : Copy.Plans.offEnded
    case .off(.billing): Copy.Plans.billingOff
    case .off(.unchecked(let since)): Copy.Plans.unchecked(since: Copy.Plans.day(since))
    case .turnedOff(_, let detail): detail
    case .screenTimeOff: Copy.Home.screenTimeOffDetail
    case .noBlocks: ""
    }
  }
}
