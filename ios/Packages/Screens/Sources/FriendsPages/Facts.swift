import Foundation
import Pages
import Promises
import Words

/// A window someone has for good, and how they came by it.
public struct OwnWindow: Codable, Sendable, Equatable {
  public enum From: String, Codable, Sendable { case bought, nights, firstFriend, gift }
  public let window: WindowID
  public let from: From

  public init(_ window: WindowID, from: From) {
    self.window = window
    self.from = from
  }
}

/// A window that can be given now, with Apple's price as Apple writes it.
public struct WindowPrice: Codable, Sendable, Equatable {
  public let window: WindowID
  public let price: String

  public init(_ window: WindowID, price: String) {
    self.window = window
    self.price = price
  }
}

/// What came of the last gift bought, so the person who paid sees it where they asked.
public struct GiftNews: Codable, Sendable, Equatable {
  public enum Kind: String, Codable, Sendable { case sent, waiting, failed, unsaved }
  public let friend: UUID
  public let window: WindowID
  public let kind: Kind

  public init(_ window: WindowID, to friend: UUID, _ kind: Kind) {
    self.window = window
    self.friend = friend
    self.kind = kind
  }
}

extension FactKey where Value == GiftNews {
  public static var giftNews: Self { .init("windows.giftNews") }
}

/// What the shop puts in a snapshot for these pages. Without them nothing is offered to lend or give.
extension FactKey where Value == [OwnWindow] {
  public static var ownWindows: Self { .init("windows.own") }
}

extension FactKey where Value == [WindowPrice] {
  /// It ends when the shop closes for the evening.
  public static var giftPrices: Self { .init("windows.giftPrices") }
}

enum Numbers {
  /// The times offered for turning in together are these minutes of an hour.
  static let timeStep = 15
  static let timesOffered = 3
  /// An ask needs a moment to be read before its time comes.
  static let soonestMinutes = 10
  /// The lock takes nothing earlier than this before the usual time.
  static let earliestLockSeconds = 6.0 * 3600
  /// And holds no longer than this.
  static let longestLockSeconds = 14.0 * 3600
  /// A light goes out in the evening: by day it's on whatever anyone chose.
  static let lightOut = TimeLimits(TimeOfDay(18), TimeOfDay(23, 55))
  static let appIcons = 4
  /// How high a friend's light stands in their own view, in heights of itself.
  static let friendsLight = 2.4
}

extension Snapshot {
  var usualHour: Int { calendar.component(.hour, from: now) }
  func clock(_ date: Date) -> String { Format.time(date, in: calendar) }

  /// Whether one tap can lock now without taking the day.
  var mayLockNow: Bool {
    guard lock.apps > 0, let span = lock.span else { return false }
    switch lock.state {
    case .open, .away: return span.lock > now && holds(span, from: now)
    default: return false
    }
  }

  /// The same, when a friend has asked for it.
  var mayLockForAFriend: Bool { mayLockNow && takesEarlierLocks }

  /// Whose agreed time this lock came at. Nil if it came at any other.
  var turnedInWith: Friend? {
    guard lock.isLocked, let span = lock.span else { return nil }
    let agreed = friendsNow.turnIns.first {
      $0.stage == .agreed && abs($0.at.timeIntervalSince(span.lock)) < 60
    }
    return friend(agreed?.friend)
  }

  /// The lock that's still to come tonight. Nil when nothing will lock.
  var lockToCome: Date? {
    guard case .open = lock.state, lock.apps > 0, let span = lock.span, span.lock > now,
      Night(containing: span.lock, in: calendar) == night
    else { return nil }
    return span.lock
  }

  /// Whether the lock would take this night's hours from an earlier time on.
  private func holds(_ span: Span, from date: Date) -> Bool {
    span.lock.timeIntervalSince(date) <= Numbers.earliestLockSeconds
      && span.unlock.timeIntervalSince(date) <= Numbers.longestLockSeconds
  }

  /// Someone with a health answer or trouble sleeping is offered no earlier lock, a friend's included,
  /// and nobody is before they've said that nothing speaks against it.
  var takesEarlierLocks: Bool {
    situation.isDisjoint(with: [.healthCaution, .troubleSleeping])
      && facts.value(.healthAnswer, at: now)?.mayOfferEarlierNapOrTest == true
  }

  /// Times to turn in together: up to this person's own lock and never after it, the last one theirs.
  var turnInTimes: [Date] {
    guard let own = lockToCome else { return [] }
    let soonest = now.addingTimeInterval(Double(Numbers.soonestMinutes) * 60)
    guard own > soonest else { return [] }
    guard takesEarlierLocks else { return [own] }
    let minute = calendar.component(.minute, from: own)
    let past = minute % Numbers.timeStep
    let last = own.addingTimeInterval(-Double(past == 0 ? Numbers.timeStep : past) * 60)
    let earlier = (0..<Numbers.timesOffered).map {
      last.addingTimeInterval(-Double($0 * Numbers.timeStep) * 60)
    }
    return earlier.reversed().filter { $0 > soonest && mayTurnIn(at: $0) } + [own]
  }

  /// Whether a yes would lock apps at that time, or at this person's own if that's earlier.
  func mayTurnIn(at date: Date) -> Bool {
    guard let own = lockToCome, takesEarlierLocks || date >= own else { return false }
    guard date > now, let span = lock.span else { return false }
    return date >= own || holds(span, from: date)
  }

  func owns(_ window: WindowID) -> Bool {
    facts.value(.ownWindows, at: now)?.contains { $0.window == window } ?? false
  }

  func friend(_ id: UUID?) -> Friend? { friendsNow.friends.first { $0.id == id } }

  /// Friends who can be written to, in this person's order.
  var heard: [Friend] { friendsNow.friends.filter { !$0.isQuiet } }

  func hasSaid(_ note: Note, to friend: UUID) -> Bool {
    friendsNow.said[friend]?.contains(note) ?? false
  }

  /// Their own window as it looks to a friend.
  var ownFriendWindow: FriendWindow {
    let look =
      friendsNow.settings.look ?? WindowLook(window: window, shape: .panes, frame: .white)
    let hour: FriendWindow.Hour =
      switch usualHour {
      case 6..<11: .morning
      case 11..<18: .day
      case 18...: .evening
      default: .night
      }
    let isOut = lock.isNight && hour == .evening
    return FriendWindow(look: look, hour: hour, lightIsOn: !isOut)
  }
}
