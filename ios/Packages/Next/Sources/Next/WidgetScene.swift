import Messages
import Promises
import StandIns
import SwiftUI
import WidgetRules
import WidgetViews
import WindowEngine
import Words

/// `new-widget-<moment>`: the widget, wide and large, at a moment of the pictures' night.
/// `new-widget-sizes` is the small one and the Lock Screen's, in the evening and locked.
struct WidgetScene: View {
  private let moment: Moment

  private enum Moment: String {
    case evening, lasthour, undo, locked, awake, morning, off, sizes
    case slept, coffee, lastcoffee, dim, free, late, five, paused, skip, outside, quiet, tint
  }

  init?(_ scene: String) {
    guard scene.hasPrefix("widget-"), let moment = Moment(rawValue: String(scene.dropFirst(7)))
    else { return nil }
    self.moment = moment
  }

  var body: some View {
    VStack(spacing: 16) {
      if moment == .sizes {
        ForEach([Moment.evening, .locked], id: \.self) { sizes($0) }
      } else {
        face(moment).frame(width: 338, height: 158).clipShape(.rect(cornerRadius: 24))
        face(moment).frame(width: 338, height: 354).clipShape(.rect(cornerRadius: 24))
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .preferredColorScheme(.dark)
  }

  private func sizes(_ moment: Moment) -> some View {
    let circle = card(moment, .lockCircle)
    return VStack(spacing: 16) {
      face(moment, .small).frame(width: 158, height: 158).clipShape(.rect(cornerRadius: 24))
      HStack(spacing: 16) {
        LockRectangle(card(moment, .lockRectangle).card).frame(width: 172, height: 76)
        LockCircle(circle.card.circle ?? .unknown, voice: circle.card.voice)
          .frame(width: 76, height: 76)
      }
    }
  }

  private func face(_ moment: Moment, _ size: WidgetSize = .wide) -> some View {
    let made = card(moment, size)
    return WidgetFace(
      made.card,
      WindowFacts(
        window: made.day.window, now: made.time, span: made.card.span, sky: made.day.sky,
        moves: false),
      oneColor: moment == .tint
    ) { _, face in
      face
    }
  }

  private func card(_ moment: Moment, _ size: WidgetSize) -> (
    card: WidgetCard, day: WidgetDay, time: Date
  ) {
    let person = People.cantStopThinking
    let calendar = person.calendar
    let (time, state) = set(moment, calendar)
    let lock = StandInLock(person)
    lock.pretend(state)
    var day = WidgetDay(
      StandInPlan(person), at: time, calendar: calendar, usual: lock.usual(), window: .rooftops,
      sky: .toronto, mayGetUp: true)
    if moment == .slept {
      day.days = []
      day.slept = .init(night: Night(containing: time, in: calendar), minutes: 433)
    }
    if moment == .late {
      day.lateEvent = .init(
        offer: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)),
        lock: time.addingTimeInterval(9 * 3600),
        ends: time.addingTimeInterval(10 * 3600))
    }
    let answer = WidgetAnswer(
      lock.status(at: time), from: time, trueUntil: time.addingTimeInterval(3600),
      zone: calendar.timeZone.identifier)
    let card = WidgetRule.card(
      at: time, in: calendar, WidgetInputs(answer: answer, day: day),
      Messenger(
        appName: AppName.current.text, plan: DayPlan(day, calendar: calendar), history: .init(),
        calendar: { calendar }), size: size)
    return (card, day, time)
  }

  private func set(_ moment: Moment, _ calendar: Calendar) -> (Date, LockState?) {
    let night = Night(year: 2026, month: 12, day: 23)
    func at(_ hour: Int, _ minute: Int) -> Date {
      night.date(at: TimeOfDay(hour, minute), in: calendar) ?? .distantPast
    }
    switch moment {
    case .evening, .sizes: return (at(18, 20), nil)
    case .lasthour: return (at(22, 50), nil)
    case .undo:
      let now = at(21, 0)
      return (now, .locked(.init(since: now, undoUntil: now.addingTimeInterval(8))))
    case .locked: return (at(23, 40), .locked(.init(since: at(23, 10))))
    case .awake: return (at(3, 12), .locked(.init(since: at(23, 10))))
    case .morning: return (at(7, 5), nil)
    case .off: return (at(18, 20), .broken(.accessOff))
    case .slept: return (at(7, 5).addingTimeInterval(86_400), nil)
    case .coffee: return (at(10, 0), nil)
    case .lastcoffee: return (at(12, 30), nil)
    case .dim: return (at(19, 30), nil)
    case .free: return (at(21, 10), nil)
    case .late: return (at(14, 40), nil)
    case .outside: return (at(7, 5), nil)
    case .quiet: return (at(16, 0), nil)
    case .tint: return (at(18, 20), nil)
    case .five:
      let now = at(1, 16).addingTimeInterval(86_400)
      return (now, .unlocked(.fiveMinutes, locksAgain: now.addingTimeInterval(300)))
    case .paused:
      return (at(18, 20), .paused(.chosen, until: at(18, 20).addingTimeInterval(86_400)))
    case .skip: return (at(18, 20), .skipped)
    }
  }
}
