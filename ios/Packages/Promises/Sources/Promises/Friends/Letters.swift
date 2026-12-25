import Foundation

/// What friends' phones say to each other, over `PostPart`: sealed, kept until it can go, and kept
/// until the friends part has it. Nothing is asked of the server between midnight and 5:00 am by this
/// phone's clock, except to close the box.
public protocol LettersPart: Sendable {
  /// Makes this phone's box, or says where to deliver now. Nothing talks to a server before this.
  func openBox(deliverTo token: Data?) async throws(PostError) -> BoxAddress
  /// Friends is off: erases the box and everything waiting. At any hour.
  func closeBox() async throws(PostError)
  /// Apple's second address, for widget refreshes. It does nothing until there's a box.
  func deliverWidgets(to token: Data) async throws(PostError)
  /// Makes a link to send to someone. Its pass and its own one-time secret are kept here, so that the
  /// hello answering it is believed. Cancel `pass` with `refuse` after the first answer, or in 7 days.
  /// Refused with `tooMany` while 20 links wait for an answer.
  func invite(look: WindowLook, name: String, timeZone: String?) async throws(PostError)
    -> Invitation
  /// Lets whoever holds the pass write here. Kept, and told later if it can't be told now. A box
  /// takes 40 passes, invitations included; one more is refused with `tooMany`.
  func allow(_ pass: WritePass) async throws(PostError)
  func refuse(_ pass: WritePass) async throws(PostError)

  /// Sends something to one friend, or keeps it to send later. After `notAfter` it's dropped instead.
  func send(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError) -> LetterSent
  /// Sends what's waiting. Called when the app is opened or woken.
  func flush() async throws(PostError)
  /// Everything that has arrived and isn't `done`, oldest first. `friends` are their public keys,
  /// with those of anyone whose link this phone has answered. Anyone else is heard only when they
  /// answer a link this phone made: their hello's `answering` is that invitation's `answer`. The same
  /// note comes back until it's `done`, so acting on one twice has to do no harm.
  func read(friends: Set<Data>) async throws(PostError) -> [Received]
  /// Called once what these said has been saved.
  func done(_ ids: Set<String>) async throws(PostError)
  /// Since when the server couldn't be reached with something waiting to go.
  func failingSince() async throws(PostError) -> Date?

  func link(for invitation: Invitation) -> URL?
  /// Nil if the link isn't an invitation.
  func invitation(from link: URL) -> Invitation?
}

/// Everything one phone can say to another. There's no moment of writing in any of them, and none may
/// be added: a note says which night, never when.
public enum NoteContent: Codable, Sendable, Equatable {
  /// Both halves of an invitation: the answer to a link, and the answer to that.
  case hello(Hello)
  case said(Note, night: Night)
  /// `at` is the agreed time still to come, as a moment, because friends may be in two time zones.
  case turnInAsk(at: Date, night: Night)
  case turnInAnswer(yes: Bool, at: Date, night: Night)
  case lend(WindowID, night: Night)
  case gift(WindowID, receipt: Data)
  case window(WindowLook)
  case timeZone(String?)
  /// "By itself": the usual hour, sent once and again only when it changes. Nil switches it off.
  case goesOutAt(TimeOfDay?)
  case takeDown

  public struct Hello: Codable, Sendable, Equatable {
    public var name: String
    public var box: BoxAddress
    /// Lets the friend who reads this write back.
    public var pass: WritePass
    public var look: WindowLook
    public var timeZone: String?
    /// The invitation's one-time secret, when this answers a link.
    public var answering: String?

    public init(
      name: String, box: BoxAddress, pass: WritePass, look: WindowLook, timeZone: String?,
      answering: String? = nil
    ) {
      self.name = Self.short(name)
      self.box = box
      self.pass = pass
      self.look = look
      self.timeZone = timeZone
      self.answering = answering
    }

    /// A hello has to fit in one note, so a very long name is cut, between whole characters.
    private static func short(_ name: String) -> String {
      var short = ""
      var size = 0
      for character in name {
        // As it will be written: a quote or a control character takes more room than it looks.
        size += character.unicodeScalars.reduce(0) {
          $0 + ($1.value < 32 ? 6 : $1 == "\"" || $1 == "\\" || $1 == "/" ? 2 : $1.utf8.count)
        }
        if size > 400 { break }
        short.append(character)
      }
      return short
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

  public init(id: String, sender: Data, content: NoteContent, order: UInt64 = 0) {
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
  /// It will never go: its time passed, or the friend's phone takes nothing from this one. Which of
  /// these it was isn't said, and a screen may not show the difference, or the moment it happened:
  /// either would say something about the friend.
  case not
}

/// What an invitation link carries. The look is in the address, so the page it opens can draw the
/// window. Everything else is after `#`, which a browser never sends anywhere.
public struct Invitation: Codable, Sendable, Equatable {
  public var look: WindowLook
  public var name: String
  public var box: BoxAddress
  /// Good for the answer to this link and nothing after: the inviter cancels it on the first answer,
  /// or after 7 days.
  public var pass: WritePass
  public var timeZone: String?
  /// Sent back, sealed, in the hello that answers this link, and nowhere else. The server never has it.
  public var answer: String

  public init(
    look: WindowLook, name: String, box: BoxAddress, pass: WritePass, timeZone: String?,
    answer: String
  ) {
    self.answer = answer
    self.look = look
    self.name = name
    self.box = box
    self.pass = pass
    self.timeZone = timeZone
  }
}
