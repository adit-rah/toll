import Messages
import Promises
import StandIns
import SwiftUI
import WidgetRules
import WidgetViews
import WindowEngine
import Words

/// `new-widget-<moment>`: the widget, wide and large, at a moment of the pictures' night.
struct WidgetScene: View {
  private let moment: Moment

  private enum Moment: String {
    case evening, lasthour, undo, locked, awake, morning, off
  }

  init?(_ scene: String) {
    guard scene.hasPrefix("widget-"), let moment = Moment(rawValue: String(scene.dropFirst(7)))
    else { return nil }
    self.moment = moment
  }

  var body: some View {
    VStack(spacing: 16) {
      face.frame(width: 338, height: 158).clipShape(.rect(cornerRadius: 24))
      face.frame(width: 338, height: 354).clipShape(.rect(cornerRadius: 24))
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .preferredColorScheme(.dark)
  }

  private var face: some View {
    let person = People.cantStopThinking
    let calendar = person.calendar
    let (time, state) = set(calendar)
    let lock = StandInLock(person)
    lock.pretend(state)
    let day = WidgetDay(
      StandInPlan(person), at: time, calendar: calendar, usual: lock.usual(), window: .rooftops,
      sky: .toronto)
    let answer = WidgetAnswer(
      lock.status(at: time), from: time, trueUntil: time.addingTimeInterval(3600),
      zone: calendar.timeZone.identifier)
    let card = WidgetRule.card(
      at: time, in: calendar, WidgetInputs(answer: answer, day: day),
      Messenger(
        appName: AppName.current.text, plan: DayPlan(day, calendar: calendar), history: .init(),
        calendar: { calendar }))
    return WidgetFace(
      card,
      WindowFacts(
        window: day.window, now: time, span: card.span, sky: day.sky, moves: false)
    ) { _, face in
      face
    }
  }

  private func set(_ calendar: Calendar) -> (Date, LockState?) {
    let night = Night(year: 2026, month: 12, day: 23)
    func at(_ hour: Int, _ minute: Int) -> Date {
      night.date(at: TimeOfDay(hour, minute), in: calendar) ?? .distantPast
    }
    switch moment {
    case .evening: return (at(18, 20), nil)
    case .lasthour: return (at(22, 50), nil)
    case .undo:
      let now = at(21, 0)
      return (now, .locked(.init(since: now, undoUntil: now.addingTimeInterval(8))))
    case .locked: return (at(23, 40), .locked(.init(since: at(23, 10))))
    case .awake: return (at(3, 12), .locked(.init(since: at(23, 10))))
    case .morning: return (at(7, 5), nil)
    case .off: return (at(18, 20), .broken(.accessOff))
    }
  }
}
