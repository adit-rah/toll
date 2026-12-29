import Foundation
import Promises
import StandIns
import Synchronization
import Testing

@testable import Friends

/// One clock for every phone in a test.
final class Clock: Sendable {
  private let time: Mutex<Date>
  init(_ start: Date) { time = Mutex(start) }
  var now: Date {
    get { time.withLock { $0 } }
    set { time.withLock { $0 = newValue } }
  }
}

func calendar(_ zone: String = "America/Toronto") -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
  return calendar
}

/// January 2027, in Toronto.
func at(_ day: Int, _ hour: Int, _ minute: Int = 0, _ zone: String = "America/Toronto") -> Date {
  calendar(zone).date(
    from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))
    ?? .distantPast
}

func night(_ day: Int) -> Night { Night(year: 2027, month: 1, day: day) }

let rooftops = WindowLook(window: .rooftops, shape: .panes, frame: .white)
let sea = WindowLook(window: .openSea, shape: .arch, frame: .wood)

/// A file in memory that can be locked, broken or full.
final class PretendStore: CircleStore {
  struct State {
    var data: Data?
    var shut = false
    var broken = false
    var isFull = false
    /// The phone dies after this many more writes.
    var writesLeft: Int?
  }
  let state = Mutex(State())
  func read() -> StoredCircle {
    state.withLock {
      if $0.shut { return .shut }
      if $0.broken { return .broken }
      guard let data = $0.data else { return .nothing }
      return (try? JSONDecoder().decode(Circle.self, from: data)).map { .circle($0) } ?? .broken
    }
  }
  func write(_ circle: Circle) -> Bool {
    state.withLock {
      if $0.shut || $0.isFull { return false }
      if let left = $0.writesLeft {
        guard left > 0 else { return false }
        $0.writesLeft = left - 1
      }
      $0.data = try? JSONEncoder().encode(circle)
      $0.broken = false
      return true
    }
  }
}

/// The widget's note, and what was in the list each time the note was taken away.
final class PretendShelf: WidgetShelf {
  struct State {
    var note: FriendsWidgetNote?
    var drawn: [FriendsWidgetNote?] = []
    var listAtClear: [Circle?] = []
    var isFull = false
    var isStuck = false
  }
  let state = Mutex(State())
  let store: PretendStore
  init(_ store: PretendStore) { self.store = store }

  var note: FriendsWidgetNote? { state.withLock { $0.note } }
  var drawn: [FriendsWidgetNote?] { state.withLock { $0.drawn } }

  func leave(_ note: FriendsWidgetNote) -> Bool {
    state.withLock {
      if $0.isFull { return false }
      $0.note = note
      return true
    }
  }
  func clear() -> Bool {
    var list: Circle?
    if case .circle(let circle) = store.read() { list = circle }
    return state.withLock {
      if $0.isStuck { return false }
      $0.listAtClear.append(list)
      $0.note = nil
      return true
    }
  }
  func drawAgain() { state.withLock { $0.drawn.append($0.note) } }
}

/// The post office's letters, with everything this phone does written down.
final class Watched: LettersPart {
  struct Sent: Sendable, Equatable {
    let at: Date
    let content: NoteContent
    let box: BoxAddress
    let notAfter: Date
  }
  struct State {
    var sent: [Sent] = []
    var refused: [WritePass] = []
    var links: [URL] = []
    var remembered: [Data] = []
    var others = 0
    var callsLeft: Int?
    var place: FriendsHere?
    var cancelled: Set<WritePass> = []
  }
  let real: StandInLetters
  let clock: Clock
  let state = Mutex(State())
  init(_ real: StandInLetters, _ clock: Clock) {
    self.real = real
    self.clock = clock
  }

  var sent: [Sent] { state.withLock { $0.sent } }
  /// Nothing more happens once the phone has died.
  private func step() throws(PostError) {
    let isDead = state.withLock { state -> Bool in
      state.others += 1
      guard let left = state.callsLeft else { return false }
      state.callsLeft = max(0, left - 1)
      return left == 0
    }
    if isDead { throw .offline }
  }

  func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  {
    try step()
    let box = try await real.openBox(deliverTo: token, after: waited)
    state.withLock { $0.place = nil }
    return box
  }
  func friendsHere() async throws(PostError) -> FriendsHere {
    if let place = state.withLock({ $0.place }) { return place }
    return try await real.friendsHere()
  }
  func deliverAlerts(to token: Data) async throws(PostError) {}
  func keysAreHere() async -> Bool { await real.keysAreHere() }
  func isCancelled(_ pass: WritePass) async throws(PostError) -> Bool {
    if state.withLock({ $0.cancelled.contains(pass) }) { return true }
    return try await real.isCancelled(pass)
  }
  func closeBox() async throws(PostError) {
    try step()
    try await real.closeBox()
  }
  func deliverWidgets(to token: Data) async throws(PostError) {}
  func invite(look: WindowLook, timeZone: String?) async throws(PostError) -> Invitation {
    try step()
    return try await real.invite(look: look, timeZone: timeZone)
  }
  func allow(_ pass: WritePass) async throws(PostError) {
    try step()
    try await real.allow(pass)
  }
  func refuse(_ pass: WritePass) async throws(PostError) {
    try step()
    state.withLock { $0.refused.append(pass) }
    try await real.refuse(pass)
  }
  func end(_ pass: WritePass) async throws(PostError) {
    try step()
    try await real.end(pass)
  }
  func remember(_ about: Data, for pass: WritePass) async throws(PostError) {
    try step()
    state.withLock { $0.remembered.append(about) }
    try await real.remember(about, for: pass)
  }
  func remembered() async throws(PostError) -> [Data] { try await real.remembered() }
  func isWaiting(to box: BoxAddress, writtenOnly: Bool) async throws(PostError) -> Bool {
    try await real.isWaiting(to: box, writtenOnly: writtenOnly)
  }
  func dropWaiting(to box: BoxAddress) async throws(PostError) {
    try step()
    try await real.dropWaiting(to: box)
  }
  func send(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError) -> LetterSent
  {
    try step()
    state.withLock {
      $0.sent.append(Sent(at: clock.now, content: content, box: box, notAfter: notAfter))
    }
    return try await real.send(content, to: box, pass: pass, notAfter: notAfter)
  }
  func queue(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError)
  {
    try step()
    state.withLock {
      $0.sent.append(Sent(at: clock.now, content: content, box: box, notAfter: notAfter))
    }
    try await real.queue(content, to: box, pass: pass, notAfter: notAfter)
  }
  func flush() async throws(PostError) { try await real.flush() }
  func read(friends: Set<Data>) async throws(PostError) -> [Received] {
    try step()
    return try await real.read(friends: friends)
  }
  func done(_ ids: Set<String>) async throws(PostError) {
    try step()
    try await real.done(ids)
  }
  func failingSince() async throws(PostError) -> Date? { try await real.failingSince() }
  func link(for invitation: Invitation) -> URL? {
    // In the same order each time, so that two runs can be compared.
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let hidden = (try? encoder.encode(invitation)) ?? Data()
    let link = URL(
      string: "https://example.invalid/w#\(hidden.map { String(format: "%02x", $0) }.joined())")
    state.withLock { $0.links += [link].compactMap(\.self) }
    return link
  }
  func invitation(from link: URL) -> Invitation? { real.invitation(from: link) }
}

/// A person with one iPhone.
final class Phone: Sendable {
  let clock: Clock
  let zone: Mutex<String>
  let store = PretendStore()
  let letters: Watched
  let shelf: PretendShelf
  private let running: Mutex<FriendsDesk>
  private static let made = Mutex(0)

  init(_ office: StandInPostOffice, _ clock: Clock, zone: String = "America/Toronto") {
    self.clock = clock
    self.zone = Mutex(zone)
    letters = Watched(
      StandInLetters(office, now: { clock.now }, calendar: calendar(zone)), clock)
    shelf = PretendShelf(store)
    running = Mutex(Self.desk(store, letters, shelf, zone))
  }

  private static func desk(
    _ store: PretendStore, _ letters: Watched, _ shelf: PretendShelf, _ zone: String
  ) -> FriendsDesk {
    let mine = calendar(zone)
    return FriendsDesk(
      store: store, letters: letters, shelf: shelf, calendar: { mine },
      newPass: {
        made.withLock {
          $0 += 1
          // One length, as real ones are.
          return WritePass(secret: "pass \(10_000 + $0)")
        }
      }, wait: { .startFresh })
  }

  var desk: FriendsDesk { running.withLock { $0 } }
  var now: FriendsNow { desk.now(at: clock.now) }
  var circle: Circle { desk.circle }

  /// The app is opened again after it was stopped.
  func restart(zone new: String? = nil) {
    if let new { zone.withLock { $0 = new } }
    let zone = zone.withLock { $0 }
    running.withLock { $0 = Self.desk(store, letters, shelf, zone) }
  }

  /// The same person's next iPhone: iCloud has their keys, and nothing else came along.
  func moveToNewIPhone() {
    store.state.withLock { $0 = PretendStore.State() }
    restart()
  }

  @discardableResult
  func tap(_ command: FriendCommand) async -> Bool { await desk.send(command, at: clock.now) }
  func look() async { await desk.lookAgain(at: clock.now) }
  /// A note to the only friend, which takes along whatever is waiting for them.
  func write(_ note: Note = .goodnight) async {
    guard let friend = now.friends.first(where: { !$0.isQuiet }) else { return }
    await tap(.send(note, to: friend.id))
  }

  /// The only friend, or the one called this.
  func friend(_ name: String? = nil) throws -> Friend {
    try #require(now.friends.first { name == nil || $0.name == name })
  }
  func window(_ name: String? = nil) throws -> FriendWindow {
    try #require(now.windows[try friend(name).id])
  }
}

/// Ada and Sam, with a window each, hung at noon on 10 January. The names are what each calls the
/// other.
struct Pair {
  let office = StandInPostOffice()
  let clock = Clock(at(10, 12))
  let ada: Phone
  let sam: Phone

  init(samIn zone: String = "America/Toronto", hung: Bool = true) async throws {
    ada = Phone(office, clock)
    sam = Phone(office, clock, zone: zone)
    await ada.tap(.setLook(rooftops))
    #expect(await ada.tap(.begin))
    guard hung else { return }
    try await hang()
  }

  func hang(_ name: String = "Samwise") async throws {
    try await Self.hang(ada, sam, name, "Adaline")
  }

  static func hang(_ one: Phone, _ other: Phone, _ others: String, _ ones: String) async throws {
    guard case .link(let link) = await one.desk.invite(others, at: one.clock.now) else {
      Issue.record("no link")
      return
    }
    #expect(await other.tap(.acceptInvitation(link, named: ones, sea)))
    // An answer is held, a day at most. The clock goes back afterwards, so tests keep their own times.
    let before = one.clock.now
    one.clock.now += 16 * 60
    await one.look()
    if one.now.friends.count == 0 || other.now.friends.count == 0 { one.clock.now = before + 86400 }
    await one.look()
    await other.look()
    one.clock.now = before
  }

  /// Past the next noon or 6 pm, so that what was held has been given out.
  func toSlot() {
    clock.now = Release.slot(after: clock.now) + 60
  }

  func both() async {
    await ada.look()
    await sam.look()
  }
}
