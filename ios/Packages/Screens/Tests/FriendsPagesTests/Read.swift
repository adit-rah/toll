import Foundation
import Pages
import Promises
import StandIns
import Words

@testable import FriendsPages

extension Phrase {
  /// As read, whatever keeps a number beside its unit.
  var plain: String { text.replacingOccurrences(of: "\u{a0}", with: " ") }
}

extension Page {
  /// Everything it says, from top to bottom.
  var said: [String] {
    var all = [title, lead].compactMap(\.self)
    if let corner { all.append(corner.label) }
    for part in parts {
      switch part {
      case .words(let phrase), .note(let phrase), .heading(let phrase): all.append(phrase)
      case .card(let card): all += [card.title, card.detail].compactMap(\.self)
      case .group(let title, let rows):
        all.append(title)
        all += rows.flatMap(\.said)
      case .rows(let rows): all += rows.flatMap(\.said)
      case .choices(_, let choices, _, _):
        all += choices.flatMap { [$0.name, $0.detail].compactMap(\.self) }
      case .windows(_, let windows, _, _):
        all += windows.flatMap { [$0.name, $0.detail].compactMap(\.self) }
      case .friendWindows(let tiles):
        all += tiles.flatMap { [$0.name, $0.detail].compactMap(\.self) }
      case .button(let button): all.append(button.label)
      case .undo(_, let phrase, _): all.append(phrase)
      case .field(_, _, let prompt, _, _): all.append(prompt)
      default: break
      }
    }
    all += [main].compactMap { $0?.label } + others.map(\.label)
    if let finePrint { all.append(finePrint) }
    if case .anywhere(let words) = wayOut { all.append(words) }
    return all.map(\.plain)
  }
  var buttons: [String] { ([main].compactMap(\.self) + others).map(\.label.plain) }
}

extension Row {
  fileprivate var said: [Phrase] {
    let last: Phrase? =
      switch end {
      case .nothing(let phrase), .opens(let phrase): phrase
      case .button(let phrase): phrase
      default: nil
      }
    return [name, detail, last].compactMap(\.self)
  }
}

let names = ["Sam", "Noor", "Leo", "Maya"]

/// The person in the pictures and their four friends, at a time on the night in them.
func at(
  _ hour: Int, _ minute: Int = 0, state: LockState? = nil,
  _ edit: (inout FriendsNow) -> Void = { _ in }
) -> Snapshot {
  var now = Snapshot.standIn(at: TimeOfDay(hour, minute), state: state)
  let hours: [FriendWindow.Hour] = [.evening, .night, .evening, .day]
  for (n, name) in names.enumerated() {
    now.friendsNow.friends[n].name = name
    let friend = now.friendsNow.friends[n]
    now.friendsNow.windows[friend.id] = FriendWindow(
      look: friend.look, hour: hours[n], lightIsOn: true)
  }
  now.friendsNow.mayWrite = hour >= 5
  edit(&now.friendsNow)
  return now
}

func id(_ n: Int) -> UUID { StandInFriends.some(4)[n].id }

func draw(_ page: PageID, _ now: Snapshot, _ state: FriendPages.State = .init(who: id(0))) -> Page {
  FriendPages.page(page, state, now)
}

/// The steps of one tap, from Sam's pages unless it says otherwise.
func tap(
  _ input: PageInput, on page: PageID, _ now: Snapshot,
  _ state: FriendPages.State = .init(who: id(0))
) -> [PageStep] {
  var state = state
  return FriendPages.tap(input, on: page, &state, now)
}

func locked(since minutes: Double = 1, from now: Date) -> LockState {
  .locked(Locked(since: now.addingTimeInterval(-minutes * 60)))
}

/// 11:00 pm on the night in the pictures.
func clock(_ hour: Int, _ minute: Int = 0) -> Date {
  Snapshot.standIn(at: TimeOfDay(hour, minute)).now
}
