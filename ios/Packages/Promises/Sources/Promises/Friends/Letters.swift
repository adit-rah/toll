import Foundation

/// What friends' phones say to each other, over `PostPart`: sealed, kept until it can go, and kept
/// until the friends part has it. Nothing is asked of the server between midnight and 5:00 am by this
/// phone's clock, except to close the box or cancel a pass.
public protocol LettersPart: Sendable {
  /// The person chose to use Friends on this phone: makes a box, or moves theirs here, which ends
  /// every waiting link. Their other iPhones then fetch, send and change nothing. Nothing talks to a
  /// server before this, and nothing else moves the box, so never call it by itself. `waited` comes
  /// from `waitForICloud`, or is `ICloudWait.startFresh`; with no keys found it throws `looking`.
  func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  /// What the Friends screen starts from. `elsewhere` asks "Use Friends on this iPhone?".
  func friendsHere() async throws(PostError) -> FriendsHere
  /// A new address for notifications. Does nothing to a box held elsewhere.
  func deliverAlerts(to token: Data) async throws(PostError)
  /// Whether this person's keys are on this phone.
  func keysAreHere() async -> Bool
  /// Whether this pass has been cancelled, here or on another of their iPhones. A friend whose pass
  /// is must be taken off the list, and letting them back makes a new one.
  func isCancelled(_ pass: WritePass) async throws(PostError) -> Bool
  /// Friends is off: erases the box and everything waiting. At any hour. On an iPhone that doesn't
  /// hold it, only what's on that iPhone goes and it throws `movedAway`: say so, and that it's turned
  /// off on the other one. "Delete everything" there stops at that.
  func closeBox() async throws(PostError)
  /// Apple's second address, for widget refreshes. Kept until this phone holds a box.
  func deliverWidgets(to token: Data) async throws(PostError)
  /// Makes a link to send to someone. Its pass and its own one-time secret are kept here, so that the
  /// hello answering it is believed. Cancel `pass` with `refuse` after the first answer. The link
  /// ends by itself in 7 days.
  /// Refused with `tooMany` while 20 links wait for an answer.
  func invite(look: WindowLook, timeZone: String?) async throws(PostError)
    -> Invitation
  /// Lets whoever holds the pass write here. Kept, and told later if it can't be told now. A box
  /// takes 40 passes, invitations included; one more is refused with `tooMany`.
  func allow(_ pass: WritePass) async throws(PostError)
  /// Removes or blocks someone: their pass is cancelled for good, at any hour, and every link still
  /// waiting ends with it. Cancelling a link's own pass ends only that link. Take their key out of
  /// `friends` too: what's held from them is then thrown away.
  func refuse(_ pass: WritePass) async throws(PostError)
  /// Cancels their pass for good, as `refuse` does, and leaves waiting links alone. Only for someone
  /// nobody chose to remove: they took their own window down, or never answered back. Removing,
  /// blocking and going quiet are `refuse`, since whoever that is may hold a link.
  func end(_ pass: WritePass) async throws(PostError)
  /// Keeps what a move to another iPhone must not lose about a friend, under the pass you gave them,
  /// after `allow`. At most 4 KB, never a name. Replaces what was there. Does nothing for a cancelled
  /// pass, and cancelling one erases it. Throws `refused` for a pass that was never allowed.
  func remember(_ about: Data, for pass: WritePass) async throws(PostError)
  /// What's remembered for the box in use, in no order. Empty with no box. iCloud brings these one by
  /// one, so on a new iPhone there may be more later.
  func remembered() async throws(PostError) -> [Data]

  /// Sends something to one friend, or keeps it to send later. After `notAfter` it's dropped instead.
  func send(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError) -> LetterSent
  /// Keeps something for the next `flush`, which hands it in held. For what goes without a tap.
  func queue(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError)
  /// Hands in what's waiting, all of it held. Called when the app is opened or woken.
  func flush() async throws(PostError)
  /// Whether anything for this box hasn't left this iPhone, or anything written.
  func isWaiting(to box: BoxAddress, writtenOnly: Bool) async throws(PostError) -> Bool
  /// Forgets what's still waiting to go to this box. At any hour, and asks the server nothing. Call it
  /// before sending them anything that should still go, such as `takeDown`.
  func dropWaiting(to box: BoxAddress) async throws(PostError)
  /// Everything that has arrived and isn't `done`, oldest first. `friends` are their public keys,
  /// with those of anyone whose link this phone has answered. Anyone else is heard only when they
  /// answer a link this phone made: their hello's `answering` is that invitation's `answer`. The same
  /// note comes back until it's `done`, so acting on one twice has to do no harm. Empty while
  /// Friends is held elsewhere.
  func read(friends: Set<Data>) async throws(PostError) -> [Received]
  /// Called once what these said has been saved.
  func done(_ ids: Set<String>) async throws(PostError)
  /// Since when the server couldn't be reached with something waiting to go.
  func failingSince() async throws(PostError) -> Date?

  func link(for invitation: Invitation) -> URL?
  /// Nil if the link isn't an invitation.
  func invitation(from link: URL) -> Invitation?
}

extension LettersPart {
  /// Returns at once if the keys are here, and otherwise gives iCloud a minute to bring them.
  public func waitForICloud() async throws -> ICloudWait {
    try await ICloudWait(arrived: { await keysAreHere() })
  }
}

extension NoteContent {
  /// Not read now, so it's always held until the one moment a day everybody's goes, by day
  /// too: then being held says nothing.
  public var mayWait: Bool {
    switch self {
    case .hello(let hello): hello.answering == nil
    case .window, .timeZone, .goesOutAt, .takeDown, .gotGift: true
    case .gift(_, _, let again): again == true
    case .said, .turnInAsk, .turnInAnswer, .lend: false
    }
  }

  public var isHello: Bool {
    if case .hello = self { true } else { false }
  }

  /// Written to be read this evening. One that misses its tap goes only with a later tap that sends
  /// something at once, never at a moment of the phone's own choosing.
  public var isWritten: Bool {
    switch self {
    case .said, .turnInAsk, .turnInAnswer, .lend: true
    default: false
    }
  }

  /// Someone is waiting for it, so by day it goes at once.
  public var isAnswer: Bool {
    if case .hello(let hello) = self { hello.answering != nil } else { false }
  }
}

/// Everything one phone can say to another. There's no moment of writing in any of them, and none may
/// be added: a note says which night, never when. Nor is there anywhere for words a person typed, and
/// none may be added: what someone calls a friend stays on their own phone.
public enum NoteContent: Codable, Sendable, Equatable {
  /// Both halves of an invitation: the answer to a link, and the answer to that.
  case hello(Hello)
  case said(Note, night: Night)
  /// `at` is the agreed time still to come, as a moment, because friends may be in two time zones.
  case turnInAsk(at: Date, night: Night)
  case turnInAnswer(yes: Bool, at: Date, night: Night)
  case lend(WindowID, night: Night)
  /// `again` is a gift sent once more because no `gotGift` came back. It shows no notification, and is
  /// taken as the first one is. Nil from a version that didn't say.
  case gift(WindowID, receipt: Data, again: Bool?)
  /// A gift has arrived, so it needn't be sent again: a fingerprint of its receipt, 32 bytes at most.
  /// It's for the sender's phone alone, and no page shows it.
  case gotGift(Data)
  case window(WindowLook)
  case timeZone(String?)
  /// "By itself": the usual hour, sent once and again only when it changes. Nil switches it off.
  case goesOutAt(TimeOfDay?)
  case takeDown

  /// What this version understands, sent sealed with every note. It goes up when a kind of note or a
  /// value inside one is added, and nothing that needs a higher one is sent to a friend who has less.
  /// Whatever is added to a note from now on is optional.
  public static let reads = 1

  public struct Hello: Codable, Sendable, Equatable {
    public var box: BoxAddress
    /// Lets the friend who reads this write back.
    public var pass: WritePass
    public var look: WindowLook
    public var timeZone: String?
    /// The invitation's one-time secret, when this answers a link.
    public var answering: String?

    public init(
      box: BoxAddress, pass: WritePass, look: WindowLook, timeZone: String?,
      answering: String? = nil
    ) {
      self.box = box
      self.pass = pass
      self.look = look
      self.timeZone = timeZone
      self.answering = answering
    }
  }
}

/// A note that's to be believed: from a friend or answering an invitation, and still in time.
public struct Received: Codable, Sendable, Equatable, Identifiable {
  /// The same each time the same note is handed over.
  public let id: String
  /// The sender's public key, proven.
  public let sender: Data
  public let content: NoteContent
  /// Where this falls among what its sender has written: a larger one was written later. Something
  /// older never replaces something newer, as with "goes out at".
  public let order: UInt64
  /// The `NoteContent.reads` of the phone that wrote it, as it was then. Nil is 1.
  public let reads: Int?

  public init(
    id: String, sender: Data, content: NoteContent, order: UInt64 = 0, reads: Int? = nil
  ) {
    self.reads = reads
    self.id = id
    self.sender = sender
    self.content = content
    self.order = order
  }
}

/// What became of something sent.
public enum LetterSent: Sendable, Equatable {
  case gone
  /// It's kept, and goes when it may and the server can be reached.
  case waiting
  /// It will never go: its time passed, or friends is off. `gone` says only that the server has it:
  /// whether the friend still takes anything from this phone is never said.
  case not
}

/// What an invitation link carries. The look is in the address, so the page it opens can draw the
/// window. Everything else is after `#`, which a browser never sends anywhere.
public struct Invitation: Codable, Sendable, Equatable {
  public var look: WindowLook
  public var box: BoxAddress
  /// Good for the answer to this link and nothing after: the inviter cancels it on the first answer,
  /// or after 7 days.
  public var pass: WritePass
  public var timeZone: String?
  /// Sent back, sealed, in the hello that answers this link, and nowhere else. The server never has it.
  public var answer: String

  public init(
    look: WindowLook, box: BoxAddress, pass: WritePass, timeZone: String?,
    answer: String
  ) {
    self.answer = answer
    self.look = look
    self.box = box
    self.pass = pass
    self.timeZone = timeZone
  }
}
