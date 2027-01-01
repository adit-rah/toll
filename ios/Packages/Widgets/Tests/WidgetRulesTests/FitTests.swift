import Foundation
import Look
import Promises
import StandIns
import Testing
import WidgetRules

/// The Home Screen widgets of the smallest iPhone, the usual one and a large one.
private let sizes: [(WidgetSize, width: Double, height: Double)] = [
  (.small, 148, 148), (.small, 158, 158), (.small, 170, 170),
  (.wide, 321, 148), (.wide, 338, 158), (.wide, 364, 170),
  (.large, 321, 324), (.large, 338, 354), (.large, 364, 382),
]

/// Lines of a sentence broken between its words, at the largest share of its size, from all of it
/// down to the least, that needs no more than so many. Nil when none does.
private func set(
  _ words: String, _ style: TypeStyle, width: Double, atMost: Int
) -> (lines: Int, scale: Double)? {
  let advances =
    switch style.weight {
    case .regular: Figtree.regular
    case .medium: Figtree.medium
    case .semibold, .bold: Figtree.semibold
    }
  let spaced = words.replacingOccurrences(
    of: "(?<=[0-9]) (?=[ap]m)", with: "\u{00A0}", options: .regularExpression)
  for scale in [1, SmallSky.leastScale] {
    let size = style.size * scale
    var lines = 1
    var line = ""
    var fits = true
    for word in spaced.split(separator: " ") {
      let longer = line.isEmpty ? String(word) : line + " " + word
      let wide = Figtree.width(longer, advances, size: size, tracking: style.tracking)
      let alone = Figtree.width(String(word), advances, size: size, tracking: style.tracking)
      guard let wide, let alone, alone <= width else {
        fits = false
        break
      }
      if wide <= width {
        line = longer
      } else {
        lines += 1
        line = String(word)
      }
    }
    if fits, lines <= atMost { return (lines, scale) }
  }
  return nil
}

private func gap(_ points: Double, _ above: TypeStyle, _ below: TypeStyle) -> Double {
  max(0, points - above.empty - below.empty)
}

/// What's wrong with a card set in a widget as the view sets it. Nil when it all fits, no smaller
/// than allowed.
private func misfit(_ card: WidgetCard, _ size: WidgetSize, _ width: Double, _ height: Double)
  -> String?
{
  let compact = size != .large
  // Beside the light in the low ones, and beside the moon in the large one.
  var room = width - 2 * SmallSky.edge
  if size == .small, let big = card.big {
    let lightLeft = width - SmallSky.edge - min(17, width * 0.103)
    room = SmallSky.room(lightLeft: lightLeft, time: SmallSky.width(of: big)) ?? room
  } else if size == .wide {
    room = width * 0.87 - 8.5 - SmallSky.edge - 5
  } else if size == .large {
    room = width * 0.78 - 10 - SmallSky.edge - 5
  }
  let lead: TypeStyle = card.big != nil ? .smallHeading : compact ? .heading : .title
  let first = card.lead != nil ? lead : .title
  var high = SmallSky.edge - first.empty
  if let words = card.lead {
    // Over a time the small one's line has the whole width.
    let wide = size == .small && card.big != nil ? width - 2 * SmallSky.edge : room
    guard let got = set(words, lead, width: wide, atMost: card.big == nil ? 3 : 2) else {
      return "“\(words)”"
    }
    high += Double(got.lines) * lead.lineHeight
  }
  if let big = card.big {
    // What its numbers count is set at half their size, which only makes it narrower.
    guard let got = set(big, .title, width: room, atMost: 1) ?? narrow(big, room) else {
      return "“\(big)”"
    }
    high += Double(got.lines) * TypeStyle.title.lineHeight
    if card.lead != nil { high += gap(12, .smallHeading, .title) }
  }
  if let note = card.note, !(compact && !card.buttons.isEmpty && card.big == nil) {
    let style: TypeStyle = compact ? .small : .lead
    guard let got = set(note, style, width: room, atMost: .max) else { return "“\(note)”" }
    high += Double(got.lines) * style.lineHeight + gap(20, card.big != nil ? .title : lead, style)
  }
  high += card.buttons.isEmpty ? 8 : 16 + 44 + 2 * 4
  return high <= height ? nil : "\(card.said): \(high) high in \(height)"
}

/// A time with its "am" at half the size.
private func narrow(_ big: String, _ room: Double) -> (lines: Int, scale: Double)? {
  let parts = big.split(separator: " ")
  var all = 0.0
  for (index, part) in parts.enumerated() {
    let unit = ["am", "pm", "h", "min"].contains(part)
    let size = TypeStyle.title.size * (unit ? TypeStyle.unit.size : 1)
    guard
      let wide = Figtree.width(
        String(part), Figtree.medium, size: size, tracking: unit ? 0 : -0.022)
    else { return nil }
    all +=
      wide + (index == 0 ? 0 : TypeStyle.title.size * TypeStyle.unit.size * TypeStyle.unit.before)
  }
  return all * SmallSky.leastScale <= room ? (1, SmallSky.leastScale) : nil
}

/// Every state at every time of day that says its own thing, over two days.
private let hours = [3, 7, 10, 13, 16, 19, 22, 23]

/// Every card the rule can make, at every Home Screen size, set in words no smaller than allowed.
@Test func everyCardsWordsFitTheirWidgetNearTheirFullSize() {
  var wrong: Set<String> = []
  var seen: Set<String> = []
  for person in People.all {
    for (day, hour) in [0, 1].flatMap({ day in hours.map { (day, $0) } }) {
      let now = at(hour, 5, person).addingTimeInterval(Double(day) * 86_400)
      for held in plans(person, at: now) {
        // A pause that ends in some days says which, and a day's name is a long word.
        let later = (2...6).map { now.addingTimeInterval(Double($0) * 86_400) }
        for state in states(now) + later.map({ .paused(.chosen, until: $0) }) {
          let inputs = WidgetInputs(answer: answer(person, at: now, state: state), day: held)
          for size in [WidgetSize.small, .wide, .large] {
            let card = WidgetRule.card(
              at: now, in: person.calendar, inputs, messages(person, held), size: size)
            // Many moments say the same, and it's set once.
            let said = "\(size) \(card.said) \(card.buttons.map(\.label))"
            guard seen.insert(said).inserted else { continue }
            for place in sizes where place.0 == size {
              if let found = misfit(card, size, place.width, place.height) {
                wrong.insert("\(size) \(place.width): \(found)")
              }
            }
          }
        }
      }
    }
  }
  #expect(wrong.isEmpty, "\(wrong.sorted().prefix(20))")
}

/// What the app may have left: a plain day, a short night, and a test with a later lock asked about.
private func plans(_ person: Person, at now: Date) -> [WidgetDay] {
  let night = Night(containing: now, in: person.calendar)
  var held = [day(person, at: at(12, 0, person), wentOutside: night)]
  var told = day(person, at: at(12, 0, person))
  told.mayGetUp = true
  told.slept = .init(night: night, minutes: 260)
  held.append(told)
  told.slept = .init(night: night, minutes: 433)
  told.test = .init(on: person.calendar.startOfDay(for: now), habit: "lateCoffee", at: now)
  held.append(told)
  told.test = .init(on: person.calendar.startOfDay(for: now), habit: "brightLights", at: now)
  told.lateEvent = .init(
    offer: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)),
    lock: at(23, 59, person), ends: now.addingTimeInterval(3600))
  held.append(told)
  return held
}
