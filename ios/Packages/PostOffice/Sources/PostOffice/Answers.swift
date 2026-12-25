import Foundation
import Promises

// The one place an answer is read. It counts only in the server's own words: the word, the status that
// goes with it and the box that was asked about. Anything else, whoever it's from, is no answer.

enum Word: String, Decodable {
  case ok, closed, gone, moved, changed, stale, refused, tooMany, notANote

  fileprivate func fits(_ status: Int, _ path: String) -> Bool {
    switch self {
    case .ok: status == 200 && path != "/close"
    case .closed: path == "/close" ? status == 200 : status == 410 && path != "/leave"
    case .gone: status == 404
    case .moved: status == 409
    case .changed: status == 409 && path == "/open"
    case .stale: status == 401
    // A bad signature, and nothing else: it says nothing about the box.
    case .refused: status == 403
    case .tooMany: status == 429
    case .notANote: status == 400
    }
  }

  /// What a word that isn't good news throws.
  var error: PostError {
    switch self {
    case .closed, .gone: .boxGone
    case .moved: .movedAway
    case .refused: .refused
    case .tooMany: .tooMany
    case .notANote: .notANote
    case .ok, .changed, .stale: .offline
    }
  }
}

struct Reply {
  let word: Word
  let body: Data
}

extension Answer {
  func reply(to path: String, about box: String) -> Reply? {
    struct Said: Decodable {
      let box: String
      let word: Word
    }
    guard let said = try? JSONDecoder().decode(Said.self, from: body), said.box == box,
      said.word.fits(status, path)
    else { return nil }
    return Reply(word: said.word, body: body)
  }
}
