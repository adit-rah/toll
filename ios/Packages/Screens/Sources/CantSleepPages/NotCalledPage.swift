import Foundation
import Pages
import Promises

/// Why someone wasn't reached.
enum NotCalled: Sendable, Equatable {
  /// The number has something in it that can't be understood.
  case cantDial(SomeoneToCall)
  case noNumber(SomeoneToCall)
  /// iPhone couldn't call, text or open it: no phone, or it said no.
  case failed(PageStep)
  /// Chosen by day. Someone is kept only if one tap will call them at night.
  case notKept(SomeoneToCall)
}

/// When a call can't be made, never silence: the number, what to do with it, and every other way to
/// reach someone.
enum NotCalledPage {
  static let words = NotCalledWords()

  static func page(_ why: NotCalled, _ now: Snapshot) -> Page {
    if case .notKept(let person) = why {
      return Page(
        .notCalled, .list, wayOut: .back, title: words.chooseOther,
        parts: [.words(words.notKept(person))],
        main: PageButton("choose", HelpPage.words.chooseContact, .main), saysItself: true)
    }
    let hasButton = HelpPage.callsEmergencyServices(now)
    return Page(
      .notCalled, .list, wayOut: .back, title: words.title(why),
      parts: [.words(words.sentence(why))]
        + (hasButton ? [] : [.words(HelpPage.words.inDangerWithNoButton)]),
      others: HelpPage.lines(now) + [other(why, now)], light: .awakeAtNight, saysItself: true)
  }

  private static func other(_ why: NotCalled, _ now: Snapshot) -> PageButton {
    switch why {
    case .cantDial, .noNumber: PageButton("choose", HelpPage.words.chooseAnother, .outline)
    case .failed, .notKept: HelpPage.person(now)
    }
  }
}
