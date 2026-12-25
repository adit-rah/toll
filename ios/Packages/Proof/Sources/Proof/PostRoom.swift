import Foundation
import Promises
import StandIns
import Synchronization

/// The stand-in post office, writing down who sent what and when, so a test can judge it and compare
/// two runs. A friends part is given one phone's `post`.
public final class PostRoom: Sendable {
  public struct Left: Sendable, Equatable {
    public let at: Date
    public let from: Int
    public let box: String
    public let shows: Bool
    public let length: Int
  }

  private struct Kept {
    var now = Date.distantPast
    var left: [Left] = []
  }
  private let kept = Mutex(Kept())
  private let office = StandInPostOffice()

  public init() {}

  func set(now: Date) { kept.withLock { $0.now = now } }
  public var left: [Left] { kept.withLock { $0.left } }

  private func note(_ member: Int, _ box: BoxAddress, _ note: SealedNote) {
    kept.withLock {
      $0.left.append(
        Left(
          at: $0.now, from: member, box: box.number, shows: note.shows, length: note.bytes.count))
    }
  }

  public func post(_ member: Int) -> any PostPart {
    Phone(room: self, member: member, post: StandInPost(office))
  }

  private struct Phone: PostPart {
    let room: PostRoom
    let member: Int
    let post: StandInPost

    func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
      -> BoxAddress
    {
      try await post.openBox(deliverTo: token, after: waited)
    }
    func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError) {
      room.note(member, box, note)
      try await post.leave(note, in: box, pass: pass)
    }
    func collect() async throws(PostError) -> [SealedNote] { try await post.collect() }
    func allow(_ pass: WritePass) async throws(PostError) { try await post.allow(pass) }
    func refuse(_ pass: WritePass) async throws(PostError) { try await post.refuse(pass) }
    func closeBox() async throws(PostError) { try await post.closeBox() }
  }
}
