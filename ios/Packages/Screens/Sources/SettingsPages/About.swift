import Foundation
import Promises
import Words

public enum About: Feature {
  public static let pages: [PageID] = [.about, .money, .factsFrom]
  public struct State: Equatable, Sendable {}

  static let words = AboutWords()

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    switch id {
    case .money: money(now)
    case .factsFrom:
      Page(
        .factsFrom, .list, wayOut: .back, title: words.factsFrom, lead: words.factsLead,
        parts: [.bullets([words.fromYou, words.fromStudies, words.sayHowSure])])
    default: about(now)
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("not-working"): [.go(.tellUs)]
    // The picture and one line. Nothing about anyone's sleep.
    case .tap("send"): [.share(.window(now.window, film: false))]
    case .tap("money"): [.go(.money)]
    case .tap("facts"): [.go(.factsFrom)]
    case .tap("privacy"): now.own[.privacyPage].map { [.openLink($0)] } ?? []
    case .tap("terms"): now.own[.termsPage].map { [.openLink($0)] } ?? []
    case .tap("restore"): [.send(.window(.restore))]
    case .tap("windows"): [.go(.windows)]
    case .leftAlone: now.lock.isNight ? [.fade] : []
    default: []
    }
  }

  private static func about(_ now: Snapshot) -> Page {
    // Nothing is sold or restored at night.
    let restore = now.lock.isNight ? [] : [Row("restore", words.restore)]
    return Page(
      .about, .list, wayOut: .back, title: words.about,
      parts: [
        .rows([Row("not-working", words.notWorking), Row("send", words.send)]),
        .rows([Row("money", words.money), Row("facts", words.factsFrom)]),
        .rows(
          (now.own[.privacyPage] == nil ? [] : [Row("privacy", words.privacy)])
            + (now.own[.termsPage] == nil ? [] : [Row("terms", words.terms)]) + restore
            + (now.own[.version].map {
              [Row("version", words.version, end: .nothing($0.phrase))]
            } ?? [])),
      ])
  }

  private static func money(_ now: Snapshot) -> Page {
    Page(
      .money, .list, wayOut: .back, title: words.money, lead: words.free,
      parts: [
        .heading(words.whatWeSell), .words(words.windowsAreSold),
        .heading(words.whatWeDont), .words(words.neverYourNights),
      ],
      others: now.lock.isNight
        ? [] : [PageButton("windows", words.seeTheWindows, .outline)])
  }
}

extension OwnKey where Value == URL {
  /// Where these are published. Without an address there's no row, so nothing opens an empty page.
  public static var privacyPage: Self { .init("settings.privacy") }
  public static var termsPage: Self { .init("settings.terms") }
}
extension OwnKey where Value == String {
  /// The app's version, as the App Store shows it.
  public static var version: Self { .init("settings.version") }
}
