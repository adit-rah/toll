import Foundation
import Promises
import Proof
import ScreenCheck

@testable import SetupPages
@testable import StandIns

/// How things stand, and what a command does to them: the real lock and the real plan where the state
/// was lived on a made-up phone, and nothing but iPhone's own questions where it wasn't.
struct World: Sendable {
  let name: String
  var now: Snapshot
  /// The phone behind `now`, when there's a real one.
  var box: PhoneBox?

  /// The same world after what a tap sent, or nil when nothing here can answer it.
  func carrying(_ steps: [PageStep], granted: Bool) async -> (World, [PageInput])? {
    var world = self
    var answers: [PageInput] = []
    var phone = box.map { Phone(copying: $0.phone) }
    for step in steps {
      switch step {
      case .ask(let question):
        world.now.allowed[question] = granted
        phone?.allowed[question] = granted
        answers.append(.answered(question, granted))
      case .send(.window(.use(let id))), .send(.window(.tryTonight(let id))),
        .send(.window(.choseFree(let id))):
        world.now.window = id
      case .send(.window(.setSky(let place))): world.now.sky = place
      case .send(.open): break
      case .send(.lock(let command)):
        guard let phone else { return nil }
        await phone.carryOut(.lock(command))
      case .send(.plan(let command)):
        guard let phone else { return nil }
        await phone.carryOut(.plan(command))
      case .send(.own(let command)):
        // What a feature keeps for itself and this phone doesn't isn't answered.
        guard let phone, phone.own.keepSetup(command) else { return nil }
      case .send, .chooseApps: return nil
      case .go, .back, .close, .fade, .call, .text, .openLink, .share, .listen, .stopListening:
        break
      }
    }
    if let phone {
      world.box = PhoneBox(phone: phone)
      var now = phone.snapshot
      (now.window, now.sky) = (world.now.window, world.now.sky)
      world.now = now
    }
    return (world, answers)
  }
}

// One task holds a phone at a time, and it copies it before anything is done to it.
struct PhoneBox: @unchecked Sendable {
  let phone: Phone
}

extension World {
  /// The states people are in. Each caller gets phones of its own.
  static func all() async -> [World] {
    var worlds: [World] = []
    func lived(_ name: String, _ phone: Phone) {
      worlds.append(
        World(name: name, now: phone.snapshot, box: PhoneBox(phone: Phone(copying: phone))))
    }
    let phone = await Phone()
    let fresh = Phone(copying: phone)
    phone.sleeps(.init(23, 40), .init(7))
    phone.page = .keepsUp
    await phone.choose("keeps", "losesTrack")
    await phone.choose("keeps", "onlyFreeTime")
    await phone.tap("answered")
    await phone.tap("use-found")
    await phone.chooseApps()
    lived("setup, plan not started", phone)
    await phone.tap("start")
    for (name, day, hour) in [
      ("by day", 7, 15), ("evening", 7, 21), ("locked", 7, 23), ("awake at night", 8, 3),
      ("morning", 8, 7), ("Sunday", 10, 19),
    ] {
      phone.go(day, hour, hour == 23 ? 50 : 15)
      lived(name, phone)
      var refused = phone.snapshot
      if hour == 15 || hour == 21 {
        refused.allowed = [
          .screenTime: false, .alarms: false, .calendar: false, .notifications: false,
        ]
        worlds.append(World(name: name + ", nothing allowed", now: refused))
      }
    }
    for moment in Pages.moments where moment.night == 0 {
      worlds.append(World(name: moment.name, now: moment.now))
    }
    lived("new phone", fresh)
    return worlds
  }
}
