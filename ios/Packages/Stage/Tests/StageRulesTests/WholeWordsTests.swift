import Look
import Pages
import Promises
import Testing
import Words

@testable import StageRules

@Suite("No word, number or time is broken")
struct WholeWordsTests {
  private let nbsp = "\u{a0}"

  @Test("A time and a phone number are held together, and other words aren't")
  func held() {
    #expect(WholeWords.held("Lock at 11:10 pm tonight") == "Lock at 11:10\(nbsp)pm tonight")
    #expect(
      WholeWords.held("This page can't call +44 (0)20 7946 0958.")
        == "This page can't call +44\(nbsp)(0)20\(nbsp)7946\(nbsp)0958.")
    #expect(
      WholeWords.held("Up near 7:00 am on 5 of 7 days") == "Up near 7:00\(nbsp)am on 5 of 7 days")
    #expect(WholeWords.held("2 amps") == "2 amps")
    #expect(WholeWords.held("") == "")
  }

  @Test("Among the largest words one with a hyphen is one piece, and nowhere else")
  func hyphens() {
    #expect(WholeWords.held("Wake-up alarm") == "Wake-up alarm")
    let held = WholeWords.held("Wake-up alarm", .accessibility5)
    #expect(held == "Wake-\u{2060}up alarm")
    #expect(WholeWords.held("1-800-799", .accessibility5) == "1-800-799")
  }

  @Test("A number is measured at any size, a long word at the largest")
  func measured() {
    #expect(WholeWords.mayNotFit("Call +44 (0)20 7946 0958", .large))
    #expect(WholeWords.mayNotFit("Notifications and questions", .accessibility5))
    #expect(!WholeWords.mayNotFit("Notifications and questions", .large))
    #expect(!WholeWords.mayNotFit("at 11:10 pm", .large))
  }

  @Test("Only the largest sizes come down, to the least and no further")
  func sizes() {
    #expect(WholeWords.sizes(.xLarge) == [.xLarge])
    let steps = WholeWords.sizes(.accessibility5)
    #expect(steps.first == .accessibility5)
    #expect(steps.last == StageNumbers.leastForALongWord)
    #expect(steps == steps.sorted { $0.scale > $1.scale })
  }

  /// "7 stops, at / your / own times", with room beside "your".
  @Test("At large text two words aren't held together, and a number still has its unit")
  func large() {
    let words = Phrase("7\(nbsp)stops, at your own\(nbsp)times")
    #expect(WholeWords.drawn(words, .accessibility5) == "7\(nbsp)stops, at your own times")
    #expect(WholeWords.drawn(words, .xxxLarge) == words.text)
  }

  @Test("What stays on one line is told by its spaces, and a held time is one piece")
  func pieces() {
    let words = WholeWords.held("Lock at 11:10 pm\ntonight")
    #expect(WholeWords.pieces(words) == ["Lock", "at", "11:10\(nbsp)pm", "tonight"])
    #expect(WholeWords.lines(words) == ["Lock at 11:10\(nbsp)pm", "tonight"])
  }

  /// A note went from one line to two between 11:10 and 11:20, and what's under it jumped.
  @Test("A note keeps the room of its longest time, whatever the time is")
  func atLongest() {
    func note(_ lock: TimeOfDay, _ unlock: TimeOfDay) -> String {
      WholeWords.atLongest("Lock at \(Format.time(lock)) and open at \(Format.time(unlock)).")
    }
    let room = "Lock at 10:00\(nbsp)pm and open at 10:00\(nbsp)pm."
    let others = stride(from: 0, to: 1440, by: 5).filter {
      note(TimeOfDay($0 / 60, $0 % 60), TimeOfDay(7)) != room
    }
    #expect(others.isEmpty)
    #expect(
      WholeWords.atLongest("At noon, 30 minutes before.") == "At 10:00\(nbsp)pm, 30 minutes before."
    )
    #expect(WholeWords.atLongest("This can’t block apps.") == "This can’t block apps.")
  }

  @Test("Only a page whose times can be changed keeps room for them")
  func stepsTimes() {
    func page(_ steps: Bool) -> Page {
      let time = Stepper(
        "a", Phrase("Wake up"), Phrase("7:00 am"), less: Phrase("Less"), more: Phrase("More"),
        steps: steps)
      return Page(PageID("a"), .list, parts: [.steppers([time]), .note(Phrase("A"))])
    }
    #expect(page(true).stepsTimes && !page(false).stepsTimes)
  }

  /// The longest words the app says, and the longest run that's held together.
  @Test(
    "Our longest words fit the narrowest iPhone's blocks at the least size",
    arguments: ["Notifications", "tomorrow’s", "conditions"])
  func longestFit(_ word: String) {
    let narrowest = 375 - Metrics.margin * 2 - Metrics.Block.inside * 2
    for style in [TypeStyle.title, .heading, .button, .name] {
      #expect(
        Fit.width(of: word, size: style.size, StageNumbers.leastForALongWord) <= narrowest)
    }
  }
}
