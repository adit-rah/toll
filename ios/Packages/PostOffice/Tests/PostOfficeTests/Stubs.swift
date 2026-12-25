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
final class Stub: Wire {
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

  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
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
