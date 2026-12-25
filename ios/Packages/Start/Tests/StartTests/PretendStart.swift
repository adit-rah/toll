import EarlierFiles
import Foundation
import Promises
import StandIns
import Synchronization

@testable import SavedFiles
@testable import Start

/// What stays on the phone between launches, and what goes wrong on it.
struct Phone: Equatable, Sendable {
  // What's there.
  var isEarlier = true
  var erasing: [Erased] = []
  /// Nil until the new lock has begun. The inner nil is a lock that began with nothing.
  var began: HandOver??
  var oldReminders = true
  var oldPlaces = true

  // What goes wrong.
  var covers = true
  var boxGoes = true
  var filesGo = true
  var seat = Seat.real
  var earlier = Read.app
  var saves = true
  var hasPlan = true
  var hasMessages = true
  var hasFriends = true

  enum Seat { case real, standIn, none }
  enum Read { case app, unfinished, shut, lost, nothing }
}

/// A phone that can die: after `steps` changes nothing more reaches it.
final class PretendStart: StartingPhone {
  private struct State {
    var phone: Phone
    var steps: Int
    var asked: [String] = []
  }
  private let state: Mutex<State>

  init(_ phone: Phone = Phone(), dyingAfter steps: Int = .max) {
    state = Mutex(State(phone: phone, steps: steps))
  }

  var phone: Phone { state.withLock { $0.phone } }
  var asked: [String] { state.withLock { $0.asked } }
  var looks: Int { asked.filter { $0 == "look" }.count }

  fileprivate func ask(_ what: String) -> Phone {
    state.withLock {
      $0.asked.append(what)
      return $0.phone
    }
  }

  fileprivate func change(_ edit: (inout Phone) -> Void) {
    state.withLock {
      guard $0.steps > 0 else { return }
      $0.steps -= 1
      edit(&$0.phone)
    }
  }

  func prepareFolders() async -> Bool { ask("folders").covers }

  func finishDeletion(at now: Date) async -> EraseResult? {
    let phone = ask("deletion")
    guard !phone.erasing.isEmpty else { return nil }
    var left: [Erased] = []
    if !phone.boxGoes, phone.erasing.contains(.box) { left.append(.box) }
    if !phone.filesGo, phone.erasing.contains(.files) { left.append(.files) }
    change { $0.erasing = left }
    return EraseResult(left: left, isNoteSafe: true)
  }

  func lock() async -> LockSeat? {
    switch ask("lock").seat {
    case .real: .real(PretendLock(self))
    case .standIn: .standIn(StandInLock(People.losesTrack))
    case .none: nil
    }
  }

  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
    switch ask("read").earlier {
    case .app: .app(Self.earlierApp(isSetUp: true), wasEnded: false)
    case .unfinished: .app(Self.earlierApp(isSetUp: false), wasEnded: false)
    case .shut: .shut
    case .lost: .lost(wasEnded: false)
    case .nothing: .nothing
    }
  }

  func stopEarlierPlaces() async {
    _ = ask("places")
    change { $0.oldPlaces = false }
  }

  func clearEarlier() async {
    _ = ask("clear")
    change { $0.oldReminders = false }
  }

  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
    ask(keeps ? "plan" : "made-up plan").hasPlan ? StandInPlan(People.losesTrack) : nil
  }

  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    ask(keeps ? "messages" : "made-up messages").hasMessages
      ? MessageParts(messages: StandInMessages(), outbox: StandInOutbox()) : nil
  }

  func friends() async -> FriendParts? {
    guard ask("friends").hasFriends else { return nil }
    let office = StandInPostOffice()
    return FriendParts(
      friends: StandInFriendsPart(), letters: StandInLetters(office), post: StandInPost(office))
  }

  static func earlierApp(isSetUp: Bool) -> EarlierApp {
    let night = """
      {"id":"sleep","kind":"sleep","name":"Sleep","isOn":true,"apps":"AQ==","appCount":4,
      "categoryCount":0,"schedule":{"rules":[{"days":[1,2,3,4,5,6,7],
      "window":{"start":"22:30","end":"07:00"}}]}}
      """
    let finished = isSetUp ? #""setupFinishedAt":"2026-11-02T00:00:00Z","# : ""
    let file = #"{"version":2,\#(finished)"blocks":[\#(night)]}"#
    guard case .app(let app) = EarlierReading(Data(file.utf8)) else {
      preconditionFailure("the sample can't be read")
    }
    return app
  }
}

/// A lock that keeps what it began with on the pretend phone.
struct PretendLock: StartingLock {
  private let phone: PretendStart
  private let rest = StandInLock(People.losesTrack)

  init(_ phone: PretendStart) { self.phone = phone }

  var isFirstTime: Bool { phone.phone.isEarlier && phone.phone.began == nil }

  func begin(with earlier: HandOver?, at now: Date) async {
    guard phone.phone.saves else { return }
    phone.change { $0.began = .some(earlier) }
  }

  func look(at now: Date) async { _ = phone.ask("look") }

  func status(at now: Date) -> LockStatus { rest.status(at: now) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await rest.send(command, at: now)
  }
  func nights() -> [NightRecord] { rest.nights() }
  func usual() -> UsualHours? { rest.usual() }
  func rules() -> NightRules { rest.rules() }
  func daytime() -> [DaytimeLock] { rest.daytime() }
  func places() -> [SavedPlace] { rest.places() }
}
