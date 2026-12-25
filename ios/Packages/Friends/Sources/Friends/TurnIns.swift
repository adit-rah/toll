import Foundation
import Promises

/// Going to bed at the same time as a friend, tonight only. This only agrees on the time: each phone's
/// own lock is moved by its own person's yes, and never by a friend.
struct TurnIns: Codable, Sendable, Equatable {
  struct Ask: Codable, Sendable, Equatable {
    var friend: UUID
    var at: Date
    var night: Night
  }
  /// Every time this person has asked for tonight, the newest last.
  var mine: [Ask] = []
  var theirs: [Ask] = []
  var agreed: Ask?
  var refused: [Ask] = []

  mutating func pass(_ now: Date, _ tonight: Night, _ calendar: Calendar) {
    mine.removeAll { $0.at <= now }
    theirs.removeAll { $0.at <= now }
    refused.removeAll { $0.at <= now }
    if let agreed, agreed.at <= now, agreed.night < tonight { self.agreed = nil }
  }

  /// Still to come, and within a day: where they are it may be another evening already.
  static func isSoon(_ at: Date, _ now: Date) -> Bool {
    at > now && at.timeIntervalSince(now) <= 86400
  }

  /// True if they've already asked for that very time: then this is the yes.
  mutating func ask(_ ask: Ask) -> Bool {
    let isYes = theirs.contains { $0.friend == ask.friend && $0.at == ask.at }
    if isYes {
      agree(ask)
      return true
    }
    refused.removeAll { $0.friend == ask.friend }
    mine.removeAll { $0.friend == ask.friend && $0.at == ask.at }
    mine.append(ask)
    return false
  }

  /// This person's own yes replaces whatever was agreed before.
  mutating func agree(_ ask: Ask) {
    agreed = ask
    theirs.removeAll { $0.friend == ask.friend }
  }

  mutating func theyAsked(_ ask: Ask) {
    // Both asked for the same time at once: that's two yeses.
    if mine.contains(where: { $0.friend == ask.friend && $0.at == ask.at }) {
      theySaidYes(to: ask)
      return
    }
    theirs.removeAll { $0.friend == ask.friend }
    theirs.append(ask)
  }

  /// Only to something that was asked. If two times were agreed, the earlier one is it, on both phones.
  mutating func theySaidYes(to ask: Ask) {
    guard mine.contains(where: { $0.friend == ask.friend && $0.at == ask.at }) else { return }
    refused.removeAll { $0.friend == ask.friend }
    if let agreed, agreed.at <= ask.at { return }
    agreed = ask
  }

  mutating func theySaidNo(to ask: Ask) {
    guard mine.contains(where: { $0.friend == ask.friend && $0.at == ask.at }) else { return }
    mine.removeAll { $0.friend == ask.friend && $0.at == ask.at }
    if agreed?.friend != ask.friend { refused.append(ask) }
  }

  mutating func forget(_ friend: UUID) {
    mine.removeAll { $0.friend == friend }
    theirs.removeAll { $0.friend == friend }
    refused.removeAll { $0.friend == friend }
    // This phone locks by itself at the time that was agreed, whatever is shown here.
    if agreed?.friend == friend { agreed = nil }
  }

  /// A friend who asks comes first, also when a time is agreed already.
  var all: [FriendsNow.TurnIn] {
    func shown(_ ask: Ask, _ stage: FriendsNow.TurnIn.Stage) -> FriendsNow.TurnIn {
      FriendsNow.TurnIn(friend: ask.friend, at: ask.at, stage: stage)
    }
    var all = theirs.map { shown($0, .theyAsk) }
    if let agreed { all.append(shown(agreed, .agreed)) }
    for (ask, stage) in refused.map({ ($0, FriendsNow.TurnIn.Stage.notTonight) })
      + mine.reversed().map({ ($0, .asked) })
    where !all.contains(where: { $0.friend == ask.friend }) {
      all.append(shown(ask, stage))
    }
    return all
  }
}
