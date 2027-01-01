import Messages
import Promises
import StandIns
import SwiftUI
import WidgetRules
import WidgetViews
import WindowEngine
import Words

/// `new-widget-<moment>`: every size of the widget at one made-up moment, the two Lock Screen ones
/// beside the small one. `-tint` after the moment draws the Home Screen ones in one color, and
/// `-wide` with the widest time there is in place of its own.
struct WidgetScene: View {
  private let moment: Moment
  private let tinted: Bool
  private var wide = false

  private enum Moment: String {
    case evening, lasthour, undo, locked, awake, morning, off
    case slept, rough, bet, test, lastcoffee, dim, free, tasks, late, five, paused, skip, outside
    case quiet
  }

  init?(_ scene: String) {
    guard scene.hasPrefix("widget-") else { return nil }
    var name = scene.dropFirst(7)
    tinted = name.hasSuffix("-tint")
    if tinted { name = name.dropLast(5) }
    if name.hasSuffix("-wide") { (wide, name) = (true, name.dropLast(5)) }
    guard let moment = Moment(rawValue: String(name)) else { return nil }
    self.moment = moment
  }

  var body: some View {
    GeometryReader { space in
      // The smallest iPhone's widgets are smaller, and its screen holds no more than those.
      sizes(narrow: space.size.width < 380)
    }
    .preferredColorScheme(.dark)
  }

  private func sizes(narrow: Bool) -> some View {
    let circle = card(.lockCircle)
    let side: CGFloat = narrow ? 148 : 158
    let across: CGFloat = narrow ? 321 : 338
    return VStack(spacing: narrow ? 6 : 16) {
      HStack(spacing: 8) {
        face(.small).frame(width: side, height: side).clipShape(.rect(cornerRadius: 24))
        VStack(spacing: 6) {
          LockRectangle(card(.lockRectangle).card).frame(width: 172, height: 76)
          LockCircle(circle.card.circle ?? .unknown, voice: circle.card.voice)
            .frame(width: 76, height: 76)
        }
      }
      face(.wide).frame(width: across, height: side).clipShape(.rect(cornerRadius: 24))
      face(.large).frame(width: across, height: narrow ? 324 : 354).clipShape(
        .rect(cornerRadius: 24))
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func face(_ size: WidgetSize) -> some View {
    var made = card(size)
    if wide, made.card.big != nil { made.card.big = "10:44 pm" }
    return WidgetFace(
      made.card,
      WindowFacts(
        window: made.day.window, now: made.time, span: made.card.sky, sky: made.day.sky,
        moves: false),
      oneColor: tinted, compact: size != .large
    ) { _, face in
      face
    }
  }

  private func card(_ size: WidgetSize) -> (card: WidgetCard, day: WidgetDay, time: Date) {
    // The drawings' person, but for the tasks, which only another has.
    let person = moment == .tasks ? People.cantStopThinking : People.losesTrack
    let calendar = person.calendar
    let (time, state) = set(calendar)
    let lock = StandInLock(person)
    // A skip is made as they would make it, so that the next lock is tomorrow's.
    if moment == .skip { _ = lock.skip(at: time) } else { lock.pretend(state) }
    var day = WidgetDay(
      StandInPlan(person), at: time, calendar: calendar, usual: lock.usual(), window: .rooftops,
      sky: .toronto, mayGetUp: true)
    add(to: &day, at: time, calendar)
    // Locked early as they would do it, so the night begins with the tap.
    let status =
      moment == .undo ? lock.would(.lockNow(from: .app), at: time).status : lock.status(at: time)
    let answer = WidgetAnswer(
      status, from: time, trueUntil: time.addingTimeInterval(3600),
      zone: calendar.timeZone.identifier)
    let card = WidgetRule.card(
      at: time, in: calendar, WidgetInputs(answer: answer, day: day),
      Messenger(
        appName: AppName.current.text, plan: DayPlan(day, calendar: calendar, size: size),
        history: .init(), calendar: { calendar }), size: size)
    return (card, day, time)
  }

  /// What the app would have left beside the plan's times.
  private func add(to day: inout WidgetDay, at time: Date, _ calendar: Calendar) {
    let night = Night(containing: time, in: calendar)
    switch moment {
    case .tasks:
      day.days = day.days.map { held in
        let at = held.night.date(at: TimeOfDay(22, 30), in: calendar) ?? time
        return WidgetDay.Day(
          night: held.night,
          lines: held.lines.map {
            $0.line == .tomorrowsTasks ? WidgetDay.Line(line: $0.line, at: at) : $0
          })
      }
    case .slept:
      day.days = []
      day.slept = .init(night: night, minutes: 433)
    case .rough: day.slept = .init(night: night, minutes: 260)
    case .test, .bet:
      let habit = moment == .test ? "lateCoffee" : "brightLights"
      let clock = moment == .test ? TimeOfDay(14, 50) : TimeOfDay(22, 0)
      day.test = .init(
        on: calendar.startOfDay(for: time), habit: habit,
        at: calendar.date(
          bySettingHour: clock.hour, minute: clock.minute, second: 0, of: time))
    case .late:
      day.lateEvent = .init(
        offer: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)),
        // Midnight, as drawn.
        lock: calendar.startOfDay(for: time).addingTimeInterval(86_400),
        ends: time.addingTimeInterval(10 * 3600))
    default: break
    }
  }

  private func set(_ calendar: Calendar) -> (Date, LockState?) {
    let night = Night(year: 2026, month: 12, day: 23)
    func at(_ hour: Int, _ minute: Int) -> Date {
      night.date(at: TimeOfDay(hour, minute), in: calendar) ?? .distantPast
    }
    let nextMorning = 86_400.0
    switch moment {
    case .evening: return (at(18, 20), nil)
    case .lasthour: return (at(22, 20), nil)
    case .undo: return (at(21, 0), nil)
    case .locked: return (at(23, 40), .locked(.init(since: at(23, 10))))
    case .awake: return (at(3, 12), .locked(.init(since: at(23, 10))))
    case .morning, .outside: return (at(7, 5), nil)
    case .off: return (at(18, 20), .broken(.accessOff))
    case .slept: return (at(7, 5).addingTimeInterval(nextMorning), nil)
    case .rough: return (at(9, 0).addingTimeInterval(nextMorning), nil)
    case .test: return (at(10, 0), nil)
    case .bet: return (at(19, 30), nil)
    case .lastcoffee: return (at(12, 30), nil)
    case .dim: return (at(22, 42), nil)
    case .free: return (at(21, 40), nil)
    case .tasks: return (at(22, 50), nil)
    case .late: return (at(14, 40), nil)
    case .quiet: return (at(16, 0), nil)
    case .five:
      let now = at(1, 16).addingTimeInterval(nextMorning)
      return (now, .unlocked(.fiveMinutes, locksAgain: now.addingTimeInterval(300)))
    case .paused:
      return (at(18, 20), .paused(.chosen, until: at(18, 20).addingTimeInterval(86_400)))
    case .skip: return (at(18, 20), nil)
    }
  }
}
