import Foundation
import Promises

extension WakeTimes {
  /// Every alarm iPhone should hold. A repeating one for each day of the week, because it needs nobody
  /// to open the app: not after a restart, a flight, a change of the clocks or a month away.
  func alarms() -> [SetAlarm] {
    // One morning of a repeating alarm can't be changed, so that day's is taken apart for a while.
    let apart = Set(nights.filter(isChanged).compactMap(usualWeekday))
    var weekly: [Int: SetAlarm] = [:]
    for night in nights.dropFirst().prefix(7) {
      guard let day = usualWeekday(night), !apart.contains(day), weekly[day] == nil,
        let time = usual(after: night)
      else { continue }
      weekly[day] = SetAlarm(.wake, .weekly(day, time), weekday: day)
    }
    let single = nights.filter {
      isChanged($0) || usualWeekday($0).map(apart.contains) == true
    }
    var ones = single.compactMap(ring).map { once(.wake, $0) }
    ones += nights.filter(isBigDay).compactMap(ring).map {
      once(.second, $0.addingTimeInterval(Numbers.secondAlarmMinutes * 60))
    }
    ones += nap.map { [SetAlarm(.nap, .once($0), weekday: nil)] } ?? []
    // iPhone may stop taking more at some number, so what matters least comes last.
    ones += nights.filter(isChanged).flatMap(weeksAfter)
    var seen: Set<UUID> = []
    return weekly.sorted { $0.key < $1.key }.map(\.value)
      + ones.filter { isAhead($0) && seen.insert($0.id).inserted }
  }

  /// Different from every other week, and not over yet.
  private func isChanged(_ night: Night) -> Bool {
    guard usual(after: night) != time(after: night) else { return false }
    return [usualRing(after: night), ring(after: night)].contains { ring in
      ring.map { $0 > snapshot.now } ?? false
    }
  }

  private func usualWeekday(_ night: Night) -> Int? {
    usualRing(after: night).map(weekday)
  }

  private func weekday(_ date: Date) -> Int { snapshot.calendar.component(.weekday, from: date) }

  func weekday(of alarm: HeldAlarm) -> Int? {
    if SetAlarm.isNap(alarm.id) { return nil }
    return switch alarm.rings {
    case .weekly(let day, _): day
    case .next(let time): snapshot.next(time).map(weekday)
    case .once(let date): weekday(date)
    case nil: nil
    }
  }

  private func weeksAfter(_ night: Night) -> [SetAlarm] {
    let time = usual(after: night)
    return (1...Numbers.weeksWithoutTheApp).compactMap { week in
      let night = night.adding(7 * week, in: snapshot.calendar)
      return time.flatMap { date($0, after: night) }.map { once(.wake, $0, spare: true) }
    }
  }

  private func once(_ kind: SetAlarm.Kind, _ date: Date, spare: Bool = false) -> SetAlarm {
    SetAlarm(kind, rings(date), weekday: weekday(date), spare: spare)
  }

  /// By the clock of wherever the phone is, as soon as that can only mean this morning.
  private func rings(_ date: Date) -> Rings {
    let time = TimeOfDay(of: date, in: calendar)
    return snapshot.next(time) == date ? .next(time) : .once(date)
  }

  private func isAhead(_ alarm: SetAlarm) -> Bool {
    if case .once(let date) = alarm.rings { date > snapshot.now } else { true }
  }

  /// Every moment ahead that someone counts on.
  var moments: [Date] {
    (nights.compactMap(ring) + [nap].compactMap { $0 }).filter { $0 > snapshot.now }.sorted()
  }

  /// The ones iPhone's own list covers, and any it still has that nobody wants.
  func covered(by held: [HeldAlarm]) -> [Date] {
    let ours = held.filter { SetAlarm.isOurs($0.id) && !$0.isRinging }
    let naps = Set(ours.filter { SetAlarm.isNap($0.id) }.compactMap(\.rings))
    let wakes = Set(ours.filter { !SetAlarm.isNap($0.id) }.compactMap(\.rings))
    let mornings = nights.compactMap { night -> Date? in
      guard let time = time(after: night), let date = date(time, after: night) else { return nil }
      let any: [Rings] = [.weekly(weekday(date), time), rings(date), .once(date)]
      return any.contains(where: wakes.contains) ? date : nil
    }
    let nap = nap.flatMap { naps.contains(.once($0)) ? $0 : nil }
    let left = snapshot.rings(in: held.filter { !SetAlarm.isNap($0.id) })
    let all = Set(mornings + left + [nap].compactMap { $0 })
    return all.filter { $0 > snapshot.now }.sorted()
  }
}
