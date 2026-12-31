#if os(macOS)
  import Foundation
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Testing
  import Words

  @testable import BadNightPages
  @testable import CantSleepPages
  @testable import DayPages
  @testable import EarlyStartsPages
  @testable import FreeTimePages
  @testable import FriendsPages
  @testable import HealthPages
  @testable import HomePages
  @testable import InvitePages
  @testable import LearnPages
  @testable import LifeChangesPages
  @testable import LockSettingsPages
  @testable import LockedPages
  @testable import MorningPages
  @testable import OtherWaysPages
  @testable import PlanPages
  @testable import QuestionPages
  @testable import SettingsPages
  @testable import SetupPages
  @testable import ShopPages
  @testable import SundayPages
  @testable import TasksPages
  @testable import TellUsPages
  @testable import TravelPages
  @testable import TrialPages
  @testable import TroublePages

  /// Every sentence of every page, drawn: iPhone may break a line elsewhere when it draws it than when
  /// it made room for it, and only what's drawn shows that. Only a Mac draws words.
  @MainActor @Suite struct LinesTests {
    private static let books: [any WordBook.Type] = [
      BadNightWords.self, CantSleepWords.self, CantSleepPages.HelpWords.self, NotCalledWords.self,
      DayWords.self, EarlyStartWords.self, FreeTimeWords.self, FriendWords.self, HealthWords.self,
      TonightWords.self, InviteWords.self, LearnWords.self, LearnPages.HelpWords.self,
      StudyWords.self, LifeChangeWords.self, LockSettingsWords.self, LockedWords.self,
      MorningWords.self, OtherWaysWords.self, PlanPageWords.self, QuestionWords.self,
      AboutWords.self, KnownWords.self, DeleteWords.self, SwitchWords.self, SettingsWords.self,
      ChangeWords.self, SetupWords.self, ShopWords.self, SundayWords.self, TasksWords.self,
      TellUsWords.self, TravelWords.self, TrialWords.self, TroubleWords.self, SharedWords.self,
      StageWords.self,
    ]

    /// iPhone SE, 15 and Pro Max.
    private static let phones = [375.0, 393, 440]

    private func styles(_ place: Place) -> [TypeStyle] {
      switch place {
      case .headline: [.title, .heading]
      case .text, .friend: [.lead, .body, .small]
      case .button: [.button]
      case .label: [.name, .small]
      case .widget, .notificationTitle, .notificationBody: []
      }
    }

    /// Whether any ink lies past the width the words were given.
    private func reachesOut(_ words: [String], _ style: TypeStyle, _ width: Double) -> Bool {
      let past = 60.0
      let view = VStack(alignment: .leading, spacing: 0) {
        ForEach(words.indices, id: \.self) {
          Text(words[$0]).typeStyle(style).fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(width: width, alignment: .leading)
      .padding(.trailing, past)
      guard let image = ImageRenderer(content: view).cgImage,
        let margin = image.cropping(
          to: CGRect(x: width + 2, y: 0, width: past - 2, height: Double(image.height)))
      else { return true }
      var ink = [UInt8](repeating: 0, count: margin.width * margin.height)
      ink.withUnsafeMutableBytes { bytes in
        let context = CGContext(
          data: bytes.baseAddress, width: margin.width, height: margin.height, bitsPerComponent: 8,
          bytesPerRow: margin.width, space: CGColorSpaceCreateDeviceGray(),
          bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
        context?.draw(margin, in: CGRect(x: 0, y: 0, width: margin.width, height: margin.height))
      }
      return ink.contains { $0 > 40 }
    }

    @Test func noLineIsDrawnPastItsPlace() {
      let lines = Set(Self.books.flatMap { $0.init(name: .current).lines })
      var out: Set<String> = []
      for style in [TypeStyle.title, .heading, .lead, .body, .name, .button, .small] {
        for text in [TextSize.large, .xxxLarge, .accessibility2] {
          let words = lines.filter { styles($0.place).contains(style) }.map {
            WholeWords.held(WholeWords.drawn($0.phrase, text))
          }.sorted()
          for (phone, inside) in Self.phones.flatMap({ [($0, 0), ($0, Metrics.Block.inside)] }) {
            // A Mac has no larger text. Words twice as large break as they do in half the width.
            let width = (phone - 2 * (Metrics.margin + inside)) / text.scale
            // Many in one picture, and alone only to tell which it was.
            for from in stride(from: 0, to: words.count, by: 50) {
              let some = Array(words[from..<min(from + 50, words.count)])
              guard reachesOut(some, style, width) else { continue }
              out.formUnion(some.filter { reachesOut([$0], style, width) })
            }
          }
        }
      }
      #expect(out.count == 0, "\(out.sorted().prefix(5))")
    }

    /// A new book is drawn here as well.
    @Test func everyBookOfThePagesIsHere() throws {
      let sources = URL(filePath: #filePath).deletingLastPathComponent()
        .appending(path: "../../Sources").standardized
      let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)
      var books = 0
      for case let file as URL in try #require(files) where file.pathExtension == "swift" {
        books += try String(contentsOf: file, encoding: .utf8).matches(of: /struct \w+: WordBook/)
          .count
      }
      // And the two that every page shares.
      #expect(Self.books.count == books + 2)
    }
  }
#endif
