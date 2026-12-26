import Foundation
import Promises
import Testing

@testable import Messages

/// Someone whose sleep times vary never gets anything timed as if they were steady.
struct VariesTests {
  /// Everything timed by when they fall asleep, then by when they wake.
  static let fromAsleep: Set<String> = ["coffee-card", "nap-before", "try-no-coffee"]
  static let fromAwake: Set<String> = ["go-outside-card", "earlier-tomorrow"]

  /// Which of those show at any hour of a day.
  private func shown(
    within: Int?, source: Source = .measured(nights: 28), changing: [FactKey<TimeOfDay>]
  ) -> Set<String> {
    var found: Set<String> = []
    for hour in 6...22 {
      var snapshot = rich(.init(hour, 5))
      for key in changing {
        snapshot.facts[key] = snapshot.facts[key].map {
          Fact($0.value, within: within, source: source, asOf: $0.asOf)
        }
      }
      let context = Context(snapshot, History(), Words(appName: name), health: .clear, event: nil)
      for recipe in Recipe.all where recipe.message(in: context) != nil {
        found.insert(recipe.id)
      }
    }
    return found.intersection(Self.fromAsleep.union(Self.fromAwake))
  }

  private let both: [FactKey<TimeOfDay>] = [.asleep, .awake]

  @Test func steadyTimesAreUsed() {
    #expect(shown(within: 30, changing: both) == Self.fromAsleep.union(Self.fromAwake))
  }

  @Test(arguments: [31, 90, nil] as [Int?])
  func timesThatVaryOrAreNotKnownWellEnoughAreNot(within: Int?) {
    #expect(shown(within: within, changing: both) == [])
    #expect(shown(within: within, changing: [.asleep]) == Self.fromAwake)
    #expect(shown(within: within, changing: [.awake]) == Self.fromAsleep)
  }

  @Test(arguments: [90, nil] as [Int?])
  func aTimeTheySetThemselvesIsUsed(within: Int?) {
    #expect(
      shown(within: within, source: .told, changing: both)
        == Self.fromAsleep.union(Self.fromAwake))
  }

  @Test func aGuessIsNot() {
    #expect(shown(within: 0, source: .startingGuess, changing: both) == [])
  }

  @Test func fewNightsAreNotEnoughToTimeByWhenTheyFallAsleep() {
    let few = shown(within: 10, source: .measured(nights: 13), changing: [.asleep])
    #expect(few == Self.fromAwake)
  }

  @Test(arguments: [(15, true), (90, false), (nil, false)] as [(Int?, Bool)])
  func goingBackNamesWhenTheyFallAsleepOnlyIfItIsSteady(within: Int?, says: Bool) throws {
    var snapshot = rich(.init(12), offer: .goBack(lock: .init(23, 10)))
    snapshot.facts[.asleep] = Fact(
      .init(0, 10), within: within, source: .measured(nights: 28), asOf: snapshot.now)
    let context = Context(snapshot, History(), Words(appName: name), health: .clear, event: nil)
    let offer = try #require(Recipe.all.first { $0.id == "offer-go-back" })
    let message = try #require(offer.message(in: context))
    #expect((message.detail != nil) == says)
  }
}
