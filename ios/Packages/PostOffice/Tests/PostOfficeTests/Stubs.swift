import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

let noon = Date(timeIntervalSince1970: 1_800_032_400)  // Noon in Toronto
let toronto: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

func moment(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
  toronto.date(from: DateComponents(year: 2027, month: month, day: day, hour: hour, minute: minute))
    ?? noon
}

/// A server that says what it's told to, and remembers what it was asked.
final class Stub: FakeServer {
  enum Reply: Sendable {
    case offline
    case status(Int, String = "")
  }
  struct Asked: Sendable {
    let path: String
    let fields: String
    let signature: String?
  }
  private let state = Mutex<(asked: [Asked], next: [Reply], always: Reply)>(([], [], .status(204)))

  var asked: [Asked] { state.withLock { $0.asked } }
  var paths: [String] { asked.map(\.path) }
  func reply(_ replies: Reply...) { state.withLock { $0.next = replies } }
  func always(_ reply: Reply) { state.withLock { $0.always = reply } }

  struct Offline: Error {}

  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let reply = state.withLock { state in
      state.asked.append(
        Asked(path: path, fields: String(decoding: body, as: UTF8.self), signature: signature))
      return state.next.isEmpty ? state.always : state.next.removeFirst()
    }
    switch reply {
    case .offline: throw Offline()
    // A yes with nothing to say, to a collect, is an empty box.
    case .status(204, _) where path == "/collect":
      return Answer(status: 200, body: Data(#"{"notes":[]}"#.utf8))
    case .status(let status, let body): return Answer(status: status, body: Data(body.utf8))
    }
  }
}

/// A clock a test can turn.
final class Clock: Sendable {
  private let time: Mutex<Date>
  init(_ start: Date = noon) { time = Mutex(start) }
  var now: Date {
    get { time.withLock { $0 } }
    set { time.withLock { $0 = newValue } }
  }
}

struct Phone {
  let wire: any Wire
  let keys = MemorySafe()
  let kept = MemorySafe()
  let clock: Clock
  let post: Post

  init(_ wire: any Wire, clock: Clock = Clock(), calendar: Calendar = toronto) {
    self.wire = wire
    self.clock = clock
    post = Post(
      wire: wire, keys: keys, kept: kept, links: links, now: { clock.now }, calendar: { calendar },
      pause: { _ in })
  }
}

let links = URL(string: "https://example.invalid/w") ?? URL(filePath: "/")

let somebody = BoxAddress(
  number: "AAAAAAAAAAAAAAAAAAAAAA", publicKey: (try? PhoneKeys().publicKey()) ?? Data())
let pass = WritePass(secret: String(repeating: "p", count: 43))

/// A pretend server answers by status alone, and this says it in the server's words. Anything that has
/// them already, or isn't the server's kind of answer, is left as it is.
func inWords(_ answer: Answer, to path: String, _ asked: Data) -> Answer {
  func fields(_ data: Data) -> [String: Any]? {
    data.isEmpty ? [:] : (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
  }
  guard var said = fields(answer.body), said["word"] == nil, let box = fields(asked)?["box"] else {
    return answer
  }
  let error = said["error"] as? String
  var status = answer.status
  let word: String
  switch status {
  case 200, 204:
    status = 200
    word = path == "/close" ? "closed" : "ok"
  case 400: word = "notANote"
  case 401: word = "stale"
  case 403: word = "refused"
  case 404 where error == "boxGone": word = "gone"
  case 409: word = error == "elsewhere" ? "moved" : "changed"
  case 410: word = "closed"
  case 429: word = "tooMany"
  default: return answer
  }
  said["box"] = box
  said["word"] = word
  let body = try? JSONSerialization.data(withJSONObject: said)
  return Answer(status: status, body: body ?? Data())
}

protocol FakeServer: Wire {
  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer
}

extension FakeServer {
  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    inWords(try await answers(path, body: body, signature: signature), to: path, body)
  }
}

extension Post {
  /// Goes on with what was begun, and says whether nothing is left. The app asks about each box
  /// instead; tests that only care whether any is left ask this.
  func finishClosingBox() async -> Bool {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    do throws(PostError) {
      if try boxesSeen().isEmpty { return true }
      do throws(PostError) { try await finishClosing() } catch .movedAway {}
      return try unseen().isEmpty
    } catch {
      return false
    }
  }
}

extension Post {
  /// What a send to each box with a note waiting would take along. The app itself never does this: a
  /// note goes only with another to the same box.
  func retryAll() async throws(PostError) {
    let waiting = Set(try loadOutbox().letters.map(\.box))
    for box in waiting.isEmpty ? [BoxAddress(number: "", publicKey: Data())] : waiting {
      _ = try await sendWaiting(to: box, began: now())
    }
  }
}
