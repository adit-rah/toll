import Foundation
import Promises

extension Recipe {
  static let morning = [goOutside, youSlept, lastCoffeeLine]

  /// A night under 5 hours. The safety check puts the driving warning in front of the number.
  static let drivingWarning = Recipe(
    "short-night", [.line], rank: .waking, about: [.sleepLength], off: .onlyiPhone,
    shows: { context in
      guard let slept = context.fact(.lastNightMinutes), slept < Numbers.shortNightMinutes
      else { return nil }
      return context.during(context.wake, context.on(context.day, 12))
    },
    words: { context in
      context.fact(.lastNightMinutes).map { (context.words.youSlept($0), nil) }
    })

  static let goOutside = Recipe(
    "go-outside", [.line], rank: .waking, about: [.reminder], off: .planLines,
    needs: [.planLine(.goOutside)],
    shows: { context in
      guard context.fact(.beenOutside) != true, let by = context.moment(.goOutside)?.at
      else { return nil }
      return context.during(
        context.wake, by.addingTimeInterval(Double(Numbers.goOutsideUntilMinutes) * 60))
    },
    words: { context in
      guard let by = context.moment(.goOutside)?.at, let wake = context.wake else { return nil }
      let dark = context.time(wake).hour < Numbers.lightFromHour
      return (
        dark ? context.words.goOutsideWhenLight : context.words.goOutside(context.clock(by)), nil
      )
    },
    buttons: { [.say($0.words.imOutside, .evening(.iWentOutside))] })

  static let youSlept = Recipe(
    "you-slept", [.line], rank: .morning, about: [.sleepLength], off: .planLines,
    shows: { context in
      guard let slept = context.fact(.lastNightMinutes), slept >= Numbers.shortNightMinutes
      else { return nil }
      return context.during(context.wake, context.on(context.day, Numbers.morningUntilHour))
    },
    words: { context in
      context.fact(.lastNightMinutes).map { (context.words.youSlept($0), nil) }
    })

  static let lastCoffeeLine = Recipe(
    "last-coffee", [.line], rank: .plan, about: [.reminder], off: .planLines,
    needs: [.appsUnlocked, .planLine(.lastCoffee)],
    shows: { context in
      context.during(
        context.on(context.day, Numbers.coffeeLineFromHour), context.moment(.lastCoffee)?.at)
    },
    words: { context in
      context.moment(.lastCoffee).map { (context.words.lastCoffee(context.clock($0.at)), nil) }
    })
}
