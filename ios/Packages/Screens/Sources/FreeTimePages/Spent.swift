import Foundation
import Pages
import Promises
import Words

/// "Was last night's free time well spent?", and what it says once that's answered.
extension FreeTimeFlow {
  public enum Answer: Sendable, Equatable { case well, notWell, never }

  static func spent(_ state: State, _ now: Snapshot) -> Page {
    let asked = state.askedAbout ?? now.lastFreeTime
    if let answer = state.answer { return saved(answer) }
    guard let asked else {
      return Page(
        .freeTimeSpent, .above, wayOut: .close, title: shared.freeTime,
        main: PageButton("done", shared.done, .main))
    }
    return Page(
      .freeTimeSpent, .above, wayOut: .close, title: words.wasItWellSpent,
      lead: words.span(
        Format.time(asked.start, in: now.calendar), Format.time(asked.end, in: now.calendar)),
      main: PageButton("yes", words.yes, .main),
      others: [PageButton("no", words.no, .main), PageButton("never", words.dontAsk)],
      beside: true)
  }

  private static func saved(_ answer: Answer) -> Page {
    let title =
      switch answer {
      case .well: words.savedWell
      case .notWell: words.savedNotWell
      case .never: words.wontAsk
      }
    return Page(
      .freeTimeSpent, .above, wayOut: .close, title: title,
      lead: answer == .never ? words.turnBackOn : words.inReview,
      main: PageButton("done", shared.done, .main),
      others: [PageButton("again", words.changeAnswer)])
  }

  static func spentTap(_ id: String, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    switch id {
    case "yes", "no":
      let well = id == "yes"
      state.askedAbout = state.askedAbout ?? now.lastFreeTime
      state.answer = well ? .well : .notWell
      return [.send(.evening(.freeTimeWas(wellSpent: well)))]
    case "never":
      state.askedAbout = state.askedAbout ?? now.lastFreeTime
      state.answer = .never
      return [.send(.evening(.stopAskingAboutFreeTime))]
    case "again": state.answer = nil
    case "done": return [.close]
    default: break
    }
    return []
  }
}
