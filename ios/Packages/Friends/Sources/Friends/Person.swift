import Foundation
import Promises

/// What someone's window looks like to others. It's all they send about themselves.
struct Seen: Codable, Sendable, Equatable {
  var look: WindowLook
  var timeZone: String?
  var goesOutAt: TimeOfDay?
}

/// A friend, as kept on this phone.
struct Person: Codable, Sendable, Equatable {
  struct Said: Codable, Sendable, Equatable {
    var note: Note
    var night: Night
    var order: UInt64
    /// The clock it's shown by, as it was when it came. A later change of theirs moves nothing.
    var zone: String?
  }
  struct Swaps: Codable, Sendable, Equatable {
    var night: Night
    var count: Int
  }
  /// What they've written to replace something, by the order they wrote it in.
  enum Subject: String, Codable, Sendable { case box, look, timeZone, goesOutAt, reads }

  /// Never sent, and not in iCloud either.
  var name = ""
  var box: BoxAddress
  /// What they gave this phone to write to them with. The link's, until they say another.
  var theirPass: WritePass
  /// What this phone gave them.
  var myPass: WritePass
  /// They've written back, or it was they who answered.
  var isSure: Bool
  /// They still have to be told how to write here, with the next thing sent to them.
  var owesHello = false
  /// The link's pass, for as long as it still works.
  var linkPass: WritePass?
  /// They've sent something other than an answer to a link.
  var hasWritten = false
  /// The night a new pass last went to them.
  var greeted: Night?

  var seen: Seen
  /// How it looks from `changesOn`. When they changed something says that they were up, so it shows
  /// at the next noon whenever it came.
  var next: Seen?
  var changesOn: Night?
  /// They took theirs down. It's gone from here at the next noon too.
  var isGone = false

  /// What they've been told of this person's window. Nil before they've been told anything.
  var told: Seen?
  /// As it was last put in iCloud.
  var remembered: Data?
  var since: Night
  /// Came back after the list was lost, and nobody has said yet whether they stay.
  var mustCheck = false
  var isPinned = false
  var isQuiet = false
  var mayTellMe = true
  /// Its window went up, and nobody has seen that said.
  var isNew = false
  /// The night here from which a first friend brings another window.
  var bringsWindowOn: Night?

  var goodnight: Night?
  var notes: [Said] = []
  /// The night here in which they said go to bed, and whether that's been answered.
  var goToBed: Night?
  var goToBedIsDone = false
  /// What this phone has sent them tonight, so the same thing goes once.
  var sent: [Said] = []
  /// When the evening ends of something written to them that hasn't left this iPhone.
  var unsentUntil: Date?
  var swaps: [Swaps] = []
  /// The `NoteContent.reads` of their version, by the newest thing they wrote. Nil is 1. A kind of note
  /// that needs more is never written to them.
  var reads: Int?
  private var orders: [String: UInt64] = [:]

  init(
    name: String, box: BoxAddress, theirPass: WritePass, myPass: WritePass, isSure: Bool,
    seen: Seen,
    since: Night
  ) {
    self.name = name
    self.box = box
    self.theirPass = theirPass
    self.myPass = myPass
    self.isSure = isSure
    self.seen = seen
    self.since = since
  }

  /// From their key, so it's the same on this person's next iPhone.
  var id: UUID { Self.id(of: box.publicKey) }

  static func id(of key: Data) -> UUID {
    var b = [UInt8](key.prefix(16))
    b += Array(repeating: 0, count: 16 - b.count)
    return UUID(
      uuid: (
        b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13],
        b[14], b[15]
      ))
  }

  /// False for something they wrote before what's here already.
  @discardableResult
  mutating func isNewest(_ order: UInt64, about subject: Subject) -> Bool {
    if let last = orders[subject.rawValue], order < last { return false }
    orders[subject.rawValue] = order
    return true
  }

  /// `tonight` is this phone's.
  func current(on tonight: Night) -> Seen {
    if let next, let changesOn, changesOn <= tonight { return next }
    return seen
  }

  /// Where their note belongs by the clock their window is drawn by or, after a flight, by the one
  /// they're on now. Nil if it's old by both.
  func zone(for note: Note, about night: Night, at now: Date, _ calendar: Calendar) -> String?? {
    // And by this phone's own clock: someone who has flown here is read before word of it arrives.
    for zone in [seen.timeZone, (next ?? seen).timeZone, nil]
    where Hours.shows(note, about: night, from: zone, at: now, calendar) {
      return .some(zone)
    }
    return nil
  }

  func isGone(on tonight: Night) -> Bool { isGone && changesOn.map { $0 <= tonight } ?? true }

  mutating func settle(on tonight: Night) {
    guard let changesOn, changesOn <= tonight, !isGone else { return }
    if let next { seen = next }
    next = nil
    self.changesOn = nil
  }

  mutating func change(on tonight: Night, _ calendar: Calendar, _ edit: (inout Seen) -> Void) {
    settle(on: tonight)
    var changed = next ?? seen
    edit(&changed)
    next = changed
    changesOn = changesOn ?? tonight.adding(1, in: calendar)
  }

  mutating func swapped(on tonight: Night, _ calendar: Calendar) {
    let first = tonight.adding(-Numbers.touchNights, in: calendar)
    swaps.removeAll { $0.night <= first }
    if let last = swaps.lastIndex(where: { $0.night == tonight }) {
      swaps[last].count += 1
    } else {
      swaps.append(Swaps(night: tonight, count: 1))
    }
  }
}

extension Seen {
  init(from decoder: any Decoder) throws {
    let kept = try decoder.container(keyedBy: CodingKeys.self)
    timeZone = try kept.decodeIfPresent(String.self, forKey: .timeZone)
    goesOutAt = try kept.decodeIfPresent(TimeOfDay.self, forKey: .goesOutAt)
    if let look = try? kept.decode(WindowLook.self, forKey: .look) {
      self.look = look
      return
    }
    // A newer version draws it in a way this one can't. The window itself is still theirs.
    let look = try kept.nestedContainer(keyedBy: LookKeys.self, forKey: .look)
    self.look = WindowLook(
      window: try look.decode(WindowID.self, forKey: .window),
      shape: (try? look.decode(WindowLook.Shape.self, forKey: .shape)) ?? .panes,
      frame: (try? look.decode(WindowLook.Frame.self, forKey: .frame)) ?? .white)
  }

  private enum LookKeys: String, CodingKey { case window, shape, frame }
}

// A field added from now on may be missing from a file, so it's read with `value(_:or:)`. One that's
// there and can't be read loses this friend's entry: a guess could undo that they were left quiet.
extension Person {
  init(from decoder: any Decoder) throws {
    let kept = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      name: try kept.value(.name, or: ""),
      box: try kept.decode(BoxAddress.self, forKey: .box),
      theirPass: try kept.decode(WritePass.self, forKey: .theirPass),
      myPass: try kept.decode(WritePass.self, forKey: .myPass),
      isSure: try kept.decode(Bool.self, forKey: .isSure),
      seen: try kept.decode(Seen.self, forKey: .seen),
      since: try kept.decode(Night.self, forKey: .since))
    owesHello = try kept.value(.owesHello, or: false)
    linkPass = try kept.decodeIfPresent(WritePass.self, forKey: .linkPass)
    hasWritten = try kept.value(.hasWritten, or: false)
    greeted = try kept.decodeIfPresent(Night.self, forKey: .greeted)
    next = try kept.decodeIfPresent(Seen.self, forKey: .next)
    changesOn = try kept.decodeIfPresent(Night.self, forKey: .changesOn)
    isGone = try kept.value(.isGone, or: false)
    told = try kept.decodeIfPresent(Seen.self, forKey: .told)
    remembered = try kept.decodeIfPresent(Data.self, forKey: .remembered)
    mustCheck = try kept.value(.mustCheck, or: false)
    isPinned = try kept.value(.isPinned, or: false)
    isQuiet = try kept.value(.isQuiet, or: false)
    mayTellMe = try kept.value(.mayTellMe, or: true)
    isNew = try kept.value(.isNew, or: false)
    bringsWindowOn = try kept.decodeIfPresent(Night.self, forKey: .bringsWindowOn)
    goodnight = try kept.decodeIfPresent(Night.self, forKey: .goodnight)
    goToBed = try kept.decodeIfPresent(Night.self, forKey: .goToBed)
    goToBedIsDone = try kept.value(.goToBedIsDone, or: false)
    reads = try kept.decodeIfPresent(Int.self, forKey: .reads)
    unsentUntil = try kept.decodeIfPresent(Date.self, forKey: .unsentUntil)
    orders = try kept.value(.orders, or: [:])
    // Gone in a night or two anyway.
    var unread: [String: [Unread]] = [:]
    notes = try kept.each(.notes, unread: &unread)
    sent = try kept.each(.sent, unread: &unread)
    swaps = try kept.each(.swaps, unread: &unread)
  }
}
