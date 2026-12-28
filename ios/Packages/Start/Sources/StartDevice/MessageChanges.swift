import Foundation
import Keeping
import Messages

extension Join where Value == History {
  /// What was said and answered here, on top of whatever is in the file by now: an answer to a
  /// notification can come in without the pages. One field at a time, and one message at a time.
  static var messages: Self {
    .changes { was, now, there in
      let was = was ?? History()
      var all = there ?? History()
      func take<T: Equatable>(_ field: WritableKeyPath<History, T>) {
        if now[keyPath: field] != was[keyPath: field] { all[keyPath: field] = now[keyPath: field] }
      }
      take(\.started)
      take(\.today)
      take(\.skipsInARow)
      take(\.questionsQuietUntil)
      take(\.quietUntil)
      take(\.askYes)
      take(\.usualOpen)
      take(\.friendSound)
      take(\.faultTold)
      take(\.unsettled)
      take(\.questionDays)
      all.kinds.take(from: was.kinds, to: now.kinds)
      all.asked.take(from: was.asked, to: now.asked)
      all.held.take(from: was.held, to: now.held)
      all.answeredQuestions.take(from: was.answeredQuestions, to: now.answeredQuestions)
      all.off.take(from: was.off, to: now.off)
      all.sent.take(from: was.sent, to: now.sent) { "\($0.id) \($0.at.timeIntervalSince1970)" }
      all.gifts.take(from: was.gifts, to: now.gifts) { "\($0.friend.id) \($0.window)" }
      return all
    }
  }
}

extension Dictionary where Value: Equatable {
  fileprivate mutating func take(from was: Self, to now: Self) {
    for (key, value) in now where was[key] != value { self[key] = value }
    for key in was.keys where now[key] == nil { self[key] = nil }
  }
}

extension Set {
  fileprivate mutating func take(from was: Self, to now: Self) {
    formUnion(now.subtracting(was))
    subtract(was.subtracting(now))
  }
}

extension Array where Element: Equatable {
  /// `name` says which entries are the same one. New ones go last, in their order.
  fileprivate mutating func take(from was: Self, to now: Self, by name: (Element) -> String) {
    let (before, after) = (Set(was.map(name)), Set(now.map(name)))
    removeAll { before.contains(name($0)) && !after.contains(name($0)) }
    for one in now where !was.contains(one) {
      if let place = firstIndex(where: { name($0) == name(one) }) {
        self[place] = one
      } else {
        append(one)
      }
    }
  }
}
