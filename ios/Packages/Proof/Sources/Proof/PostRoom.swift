import Foundation
import Promises
import Synchronization

/// A post office in memory that writes down everything that reaches it, so a test can compare what two
/// runs sent. A friends part is given one phone's `post`.
public final class PostRoom: Sendable {
  public struct Left: Sendable, Equatable {
    public let at: Date
    public let box: String
    public let shows: Bool
    public let length: Int
  }

  private struct Kept {
    var now = Date.distantPast
    var boxes: [String: [SealedNote]] = [:]
    var passes: [String: Set<WritePass>] = [:]
    var left: [Left] = []
  }
  private let kept = Mutex(Kept())

  public init() {}

  func set(now: Date) { kept.withLock { $0.now = now } }
  public var left: [Left] { kept.withLock { $0.left } }

  /// The box of the phone with this number is always "box-<number>".
  public func post(_ member: Int) -> any PostPart { Phone(room: self, number: "box-\(member)") }

  private struct Phone: PostPart {
    let room: PostRoom
    let number: String

    func openBox(deliverTo token: Data?) async throws(PostError) -> BoxAddress {
      room.kept.withLock { $0.boxes[number] = $0.boxes[number] ?? [] }
      return BoxAddress(number: number, publicKey: Data(number.utf8))
    }

    func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError) {
      let failed: PostError? = room.kept.withLock { kept in
        kept.left.append(
          Left(at: kept.now, box: box.number, shows: note.shows, length: note.bytes.count))
        guard note.bytes.count == SealedNote.length else { return .notANote }
        guard kept.boxes[box.number] != nil else { return .boxGone }
        guard kept.passes[box.number]?.contains(pass) == true else { return .refused }
        kept.boxes[box.number]?.append(note)
        return nil
      }
      if let failed { throw failed }
    }

    func collect() async throws(PostError) -> [SealedNote] {
      let notes: [SealedNote]? = room.kept.withLock { kept in
        defer { if kept.boxes[number] != nil { kept.boxes[number] = [] } }
        return kept.boxes[number]
      }
      guard let notes else { throw .boxGone }
      return notes
    }

    func allow(_ pass: WritePass) async throws(PostError) {
      room.kept.withLock { _ = $0.passes[number, default: []].insert(pass) }
    }

    func refuse(_ pass: WritePass) async throws(PostError) {
      room.kept.withLock { _ = $0.passes[number]?.remove(pass) }
    }

    func closeBox() async throws(PostError) {
      room.kept.withLock {
        $0.boxes[number] = nil
        $0.passes[number] = nil
      }
    }
  }
}
