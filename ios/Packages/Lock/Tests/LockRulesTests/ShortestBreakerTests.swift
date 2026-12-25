import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// A lock that begins with less than 15 minutes to go: it ends by itself, and one that's over stays over.
struct ShortestBreakerTests {
  private let study = UUID()

  enum Kind: CaseIterable { case daytime, usual, tonight }
  enum Trouble: CaseIterable { case none, noEnd, noneTaken, unsure, oneLost }
  /// What happened after the start, before the lock looked.
  enum Way: CaseIterable { case lateCall, pauseEnds, resumed, cameHome, saved, accessBack }

  private let home = SavedPlace(
    id: UUID(), name: "", latitude: 1, longitude: 1, meters: 100, isHome: true)

  /// 4:00 to 4:15 pm, set up at 2 pm.
  private func made(_ kind: Kind, atHome: Bool = false) throws -> Lived {
    let hours = (TimeOfDay(16), TimeOfDay(16, 15))
    let lived = kind == .usual ? try Lived.setUp(lock: hours.0, unlock: hours.1) : try Lived.setUp()
    if atHome {
      lived.send(.savePlace(home))
      lived.send(.setRules(NightRules(onlyAtHome: true)))
      lived.phone.places = [home.id: false]
    }
    switch kind {
    case .usual: break
    case .daytime: lived.send(daytime(atHome ? home.id : nil))
    case .tonight:
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(17), unlock: .init(23)))))
      lived.send(.tonight(Span(lock: try lived.date(7, 16), unlock: try lived.date(7, 16, 15))))
    }
    return lived
  }
  private func daytime(_ place: UUID? = nil) -> LockCommand {
    .saveDaytime(
      DaytimeLock(
        id: study, name: "", weekdays: Set(1...7), from: .init(16), to: .init(16, 15), place: place)
    )
  }

  private func upset(_ lived: Lived, _ trouble: Trouble) {
    switch trouble {
    case .none: break
    case .noEnd: lived.phone.refuses = { $0.name.hasPrefix("end") }
    case .noneTaken: lived.phone.refuses = { _ in true }
    case .unsure: lived.phone.ticks = Ticks(boot: "again", seconds: 0)
    case .oneLost:
      lived.phone.timers = lived.phone.timers.filter { !$0.key.hasSuffix("1600-1615") }
    }
  }

  @Test(arguments: Kind.allCases, Way.allCases) func whatBeginsLateEnds(kind: Kind, way: Way) throws
  {
    for trouble in Trouble.allCases {
      for late in [0.0, 1, 30, 119, 120, 121, 180] {
        let lived = try made(kind, atHome: way == .cameHome)
        let start = try lived.date(7, 16)
        let what = "\(kind) \(way) \(trouble) \(late)"
        switch way {
        case .pauseEnds: lived.send(.pause(.ill, until: start + late))
        case .resumed: lived.send(.pause(.chosen, until: nil))
        case .saved where kind == .daytime: lived.send(.deleteDaytime(study))
        case .accessBack: lived.phone.access = .off
        default: break
        }
        if way != .lateCall { lived.use(to: start - 60) }
        lived.now = start + late
        upset(lived, trouble)
        switch way {
        case .lateCall, .pauseEnds: lived.hear()
        case .resumed: lived.send(.resume)
        case .cameHome:
          lived.phone.places = [home.id: true]
          lived.ask(nil, .place)
        case .saved: if kind == .daytime { lived.send(daytime()) }
        case .accessBack:
          lived.phone.access = .allowed
          lived.ask(nil)
        }
        let began = lived.isShut
        if late > 120, way != .saved { #expect(!began, "\(what): shut with too little left") }
        // Nobody opens the app again.
        for time in [start + 15 * 60, start + 16 * 60] {
          lived.phone.ticks?.seconds += time.timeIntervalSince(lived.now)
          lived.now = time
          lived.hear()
        }
        #expect(!lived.isShut, "\(what): still shut at \(lived.now), began \(began)")
      }
    }
  }

  /// Let go in the first moments, by hand or by the clock, and looked at every 10 seconds after.
  @Test(arguments: Kind.allCases, 0..<4) func whatIsOverStaysOver(kind: Kind, how: Int) throws {
    let lived = try made(kind)
    let start = try lived.date(7, 16)
    if how == 0 { lived.send(kind == .daytime ? .skipDaytimeToday(study) : .skipTonight) }
    lived.now = start + 1
    lived.hear()
    switch how {
    case 1: if kind != .daytime { lived.send(.imUp) } else { lived.now += 900 }
    case 2: lived.now += 900
    case 3: lived.send(.unlock(.urgent))
    default: break
    }
    lived.ask(nil)
    if how == 2 {
      #expect(!lived.isShut)
      lived.now = start + 5
    }
    for _ in 0..<(how == 3 ? 28 : 85) {
      lived.now += 10
      lived.hear()
      lived.ask(nil)
      #expect(!lived.isShut, "\(kind) \(how) at \(lived.now)")
      if lived.isShut { return }
    }
  }

  /// The status names a night's lock for as long as it would still begin, second by second.
  @Test(arguments: [Kind.usual, .tonight]) func whatItSaysAroundTheStart(kind: Kind) throws {
    let lived = try made(kind)
    let start = try lived.date(7, 16)
    for late in stride(from: -3.0, through: 200, by: 1) {
      let other = Lived(copying: lived)
      other.now = start + late
      let (night, state) = (other.status.span, other.status.state)
      other.ask(nil)
      if late >= 0 { #expect(other.isShut == (night?.lock == start), "\(late): \(state)") }
    }
  }
}
