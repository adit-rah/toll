#if os(macOS)
  import Foundation
  import Pages
  import Promises
  import SwiftUI
  import Testing

  @testable import Stage

  /// Reduce Motion turned on while the light goes down: no page is seen with another one's light.
  @MainActor @Suite(.serialized) struct MoonDrawnTests {
    private static let red = Color(.sRGB, red: 0.8, green: 0, blue: 0)
    private static let green = Color(.sRGB, red: 0, green: 0.8, blue: 0)
    private static let blue = Color(.sRGB, red: 0, green: 0, blue: 0.8)

    /// The light on its way is green, and the night that stands is blue.
    private static func byLight(_ asked: StageBackdrop) -> Red {
      Red(color: asked.arriving != nil ? green : asked.afterLock ? blue : red)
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
#endif
