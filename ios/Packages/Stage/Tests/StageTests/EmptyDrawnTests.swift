#if os(macOS)
  import Foundation
  import Pages
  import Promises
  import SwiftUI
  import Testing

  @testable import Stage

  /// With Reduce Motion there's a moment between two pages with nothing on the screen. A page that takes
  /// long to be drawn doesn't make it longer.
  @MainActor @Suite(.serialized) struct EmptyDrawnTests {
    /// The window that takes long, once each time it's asked to.
    @MainActor private final class Slow {
      let seconds: Double
      private var isTonights: Bool?

      init(_ seconds: Double) { self.seconds = seconds }

      func next(isTonights: Bool) { self.isTonights = isTonights }

      func draw(isTonights: Bool) {
        guard self.isTonights == isTonights else { return }
        self.isTonights = nil
        let until = ContinuousClock.now + .seconds(seconds)
        while ContinuousClock.now < until {}
      }

      var hasDrawn: Bool { isTonights == nil }
    }

    /// The shortest of five, since a Mac with much to do adds to some of them. What a page's own drawing
    /// adds is in every one.
    @Test(
      arguments: [(PageID.tonight, PageID.question), (PageID.question, PageID.tonight)], [0, 0.3])
    func hardlyAMomentWithNothingOnTheScreen(_ pages: (PageID, PageID), draws: Double) async throws
    {
      let (from, to) = pages
      let slow = Slow(draws)
      let phone = Phone(at: from, lessMotion: true) { asked in
        let isTonights = asked.skyLight == .byTheClock
        return Red(color: .red) { slow.draw(isTonights: isTonights) }
      }
      _ = try await phone.still()
      var empty: [Double] = []
      for _ in 0..<5 {
        slow.next(isTonights: to == .tonight)
        phone.take(.open(to))
        let film = try await phone.film(1.2)
        #expect(slow.hasDrawn, "the page that came wasn't the slow one")
        empty.append(try longest(film.map { ($0.at, try #require(Drawing($0.1)).isEmpty) }))
        _ = try await phone.still()
        phone.take(.open(from))
        _ = try await phone.still()
      }
      let said = empty.map { String(Int($0 * 1000)) }.joined(separator: ", ")
      #expect(try #require(empty.min()) < 0.15, "empty for \(said) ms")
      phone.close()
    }

    /// From the last picture with something on it to the next one, if there was an empty one between them.
    /// While a page is drawn no picture can be taken, so the empty ones alone would say too little.
    private func longest(_ film: [(at: Double, isEmpty: Bool)]) -> Double {
      let some = film.filter { !$0.isEmpty }.map(\.at)
      let gaps = zip(some, some.dropFirst()).filter { one, two in
        film.contains { one < $0.at && $0.at < two }
      }
      return gaps.map { $1 - $0 }.max() ?? 0
    }
  }
#endif
