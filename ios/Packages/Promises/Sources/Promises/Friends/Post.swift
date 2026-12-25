import Foundation

/// Carries sealed notes. The only part that talks to a server, and it can't open what it carries.
public protocol PostPart: Sendable {
  func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  /// Says nothing about the other phone: a note it doesn't take is dropped, and nothing is thrown.
  func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError)
  /// Hands over what's waiting and erases it there.
  func collect() async throws(PostError) -> [SealedNote]
  func allow(_ pass: WritePass) async throws(PostError)
  func refuse(_ pass: WritePass) async throws(PostError)
  func closeBox() async throws(PostError)
}

/// That iCloud has had its chance to bring this person's keys to a new iPhone, without which opening a
/// box would make new ones. There's no way to have one but to wait, or to see the keys arrive.
public struct ICloudWait: Sendable {
  /// Asks `arrived` every 2 seconds for up to a minute. Throws if the waiting was cut short.
  /// Whether keys may be made: theirs came, or the person said to start fresh.
  public let found: Bool

  /// "Start fresh", chosen by the person after being told this phone is still looking.
  public static let startFresh = ICloudWait(found: true)

  private init(found: Bool) { self.found = found }

  public init(
    arrived: @Sendable () async -> Bool,
    pause: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
  ) async throws {
    for _ in 0..<30 {
      if await arrived() {
        found = true
        return
      }
      try await pause(.seconds(2))
    }
    found = false
  }
}

/// A random number and a public key. No account, name, email or phone number.
public struct BoxAddress: Codable, Sendable, Hashable {
  public let number: String
  public let publicKey: Data

  public init(number: String, publicKey: Data) {
    self.number = number
    self.publicKey = publicKey
  }
}

/// Lets one friend's phone leave notes. Cancelling it is how someone leaves.
public struct WritePass: Codable, Sendable, Hashable {
  public let secret: String
  public init(secret: String) { self.secret = secret }
}

/// Always the same length, whatever is inside.
public struct SealedNote: Codable, Sendable, Hashable {
  public static let length = 1024
  public let bytes: Data
  /// Whether iPhone may show something. A goodnight only redraws the widget. It is the one thing about
  /// a note the server learns, because Apple has to be told how to deliver it.
  public let shows: Bool

  public init(bytes: Data, shows: Bool) {
    self.bytes = bytes
    self.shows = shows
  }
}

public enum PostError: Error, Sendable, Equatable {
  case offline, refused, tooMany, boxGone, notANote
  /// It's between midnight and 5:00 am by this phone's clock, when nothing is asked of the server.
  /// Keep what was to be sent and try later.
  case notNow
  /// This phone couldn't write down what was asked, so none of it will happen later by itself.
  case notSaved
  /// This phone hasn't found their keys and won't make new ones by itself: say it's still looking,
  /// and offer to start fresh.
  case looking
  /// Friends is on another of their iPhones. Nothing is done from this one until they move it here.
  case movedAway
}

/// Where this person's Friends is, as far as this iPhone knows.
public enum FriendsHere: Sendable, Equatable {
  case notFound, here, elsewhere
}
