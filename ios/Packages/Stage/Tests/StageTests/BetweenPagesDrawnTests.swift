#if os(macOS)
  import Foundation
  import Pages
  import Promises
  import StageRules
  import StandIns
  import SwiftUI
  import Testing

  @testable import Stage

  /// With Reduce Motion one page goes, and only then does the next one come. Filmed as fast as it can be.
  @MainActor @Suite(.serialized) struct BetweenPagesDrawnTests {
    private static let red = Color(.sRGB, red: 0.8, green: 0, blue: 0)
    private static let green = Color(.sRGB, red: 0, green: 0.8, blue: 0)
    private static let blue = Color(.sRGB, red: 0, green: 0, blue: 0.8)

    /// Tonight's view is blue and a question's is red.
    private static func byPage(_ asked: StageBackdrop) -> Red {
      Red(color: asked.skyLight == .byTheClock ? blue : red)
    }

    /// The light on its way is green, and the night that stands is blue.
    private static func byLight(_ asked: StageBackdrop) -> Red {
      Red(color: asked.arriving != nil ? green : asked.afterLock ? blue : red)
    }

    @Test(
      arguments: [(PageID.tonight, PageID.question), (PageID.question, PageID.tonight)],
      [false, true])
    func neverOnePagesWordsOverTheOthersView(_ pages: (PageID, PageID), isSlow: Bool) async throws {
      let (from, to) = pages
      let phone = Phone(at: from, lessMotion: true, paint: Self.byPage)
      _ = try await phone.still()
      let old = try #require(Drawing(phone.picture(), every: 2))
      phone.take(.open(to))
      _ = try await phone.still()
      let words = Ink(old, try #require(Drawing(phone.picture(), every: 2)))
      try #require(words.old.count > 10 && words.new.count > 10)
      // A Mac with much to do takes few pictures, so it goes there again until both were seen half-way.
      var (went, came, last) = (false, false, "")
      let busy = isSlow ? Phone.busy() : nil
      defer { busy?.cancel() }
      for _ in 0..<20 where !(went && came) {
        phone.take(.open(from))
        _ = try await phone.still()
        phone.take(.open(to))
        let film = try await phone.film(0.8)
        let seen = try film.map { ($0.at, words.seen(in: try #require(Drawing($0.1, every: 2)))) }
        let said = seen.map { at, now in "\(Int(at * 1000)): \(now.said)" }.joined(separator: "; ")
        #expect(seen.allSatisfy { !$0.1.isMixed }, "\(said)")
        last = said
        went = went || seen.contains { (0.1..<0.9).contains($0.1.words.old) }
        came = came || seen.contains { (0.1..<0.9).contains($0.1.words.new) }
      }
      #expect(went && came, "nothing was seen half-way, last \(last)")
      phone.close()
    }

    enum Next: String, CaseIterable, Sendable { case undo, tab, question, nothing }

    /// Reduce Motion turned on while the light goes down. The night that stands has its moon, so it's never
    /// seen on the page the light is still on.
    @Test(arguments: Next.allCases, [0.5, 1.5])
    func neverTheMoonOnThePageOfTheLight(_ next: Next, after: Double) async throws {
      let phone = Phone(paint: Self.byLight)
      _ = try await phone.still()
      phone.turns(to: Phone.night)
      try await Task.sleep(for: .seconds(after))
      phone.now.lessMotion = true
      try await Task.sleep(for: .seconds(0.1))
      let before = try phone.drawn().view
      #expect(before.y > before.z + 0.3, "the light is on its way: \(before)")
      switch next {
      case .undo: phone.turns(to: Phone.evening)
      case .tab: phone.now.stage?.show(.settings)
      case .question: phone.take(.open(.question))
      case .nothing: phone.now.stage?.draw(Phone.night)
      }
      // As long as the old page takes to go.
      let film = try await phone.film(0.13)
      let views = try film.map { ($0.at, try #require(Drawing($0.1)).view) }
      let said = views.map { "\(Int($0 * 1000)): \($1.hundredths)" }.joined(separator: "; ")
      #expect(views.allSatisfy { $0.1.z < $0.1.y + 0.15 }, "\(next) after \(after): \(said)")
      phone.close()
    }
  }

  extension Drawing {
    /// The color of the view, where no words are.
    fileprivate var view: SIMD3<Double> { colors[8 * wide + wide - 2] }
  }

  extension SIMD3<Double> {
    fileprivate var hundredths: [Int] { [x, y, z].map { Int(($0 * 100).rounded()) } }
  }

  /// The points that one page has words on and the other hasn't, each with one beside it that's clear.
  private struct Ink {
    struct Seen {
      var words = (old: 0.0, new: 0.0)
      /// How red the view is, or how blue below 0.
      var view = 0.0
      var isMixed: Bool {
        words.old > 0.1 && view * was < -0.1 || words.new > 0.1 && view * was > 0.1
      }
      let was: Double
      var said: String {
        [words.old, words.new, view].map { String(format: "%.2f", $0) }.joined(separator: " ")
      }
    }

    typealias Point = (at: Int, clear: Int, full: Double)
    private(set) var old: [Point] = []
    private(set) var new: [Point] = []
    private let was: Double

    init(_ old: Drawing, _ new: Drawing) {
      let wide = old.wide
      func apart(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        let d = a - b
        return max(abs(d.x), abs(d.y), abs(d.z))
      }
      for at in old.colors.indices {
        let clear = at / wide * wide + wide - 2
        let (one, two) = (
          apart(old.colors[at], old.colors[clear]), apart(new.colors[at], new.colors[clear])
        )
        if one > 0.4, two < 0.03 { self.old.append((at, clear, one)) }
        if two > 0.4, one < 0.03 { self.new.append((at, clear, two)) }
      }
      was = old.view.x > old.view.z ? 1 : -1
    }

    func seen(in now: Drawing) -> Seen {
      func share(_ points: [Point]) -> Double {
        points.map { point in
          let d = now.colors[point.at] - now.colors[point.clear]
          return max(abs(d.x), abs(d.y), abs(d.z)) / point.full
        }.reduce(0, +) / Double(max(points.count, 1))
      }
      var seen = Seen(was: was)
      seen.words = (share(old), share(new))
      seen.view = now.view.x - now.view.z
      return seen
    }
  }
#endif
