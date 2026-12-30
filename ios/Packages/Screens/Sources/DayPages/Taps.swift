import Pages
import Promises
import TheDay

extension YourDay {
  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    // Once apps are locked, a phone left face up goes dark.
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    if input == .tap("done") { return [.close] }
    if now.lock.isNight { return [] }
    switch input {
    case .tap("start"):
      guard Gap.offered(now) != nil else { return [.close] }
      // The timer runs either way. Only the ring needs iPhone's yes.
      let asks: [PageStep] = now.allowed[.alarms] == nil ? [.ask(.alarms)] : []
      return asks + own(.startTimer) + [.go(.gapTimer)]
    case .tap("not-now"): return own(.notNow) + [.close]
    case .tap("end"): return own(.endTimer) + [.close]
    case .tap("ask"): return [.ask(.calendar)]
    // Their no is an answer, so this isn't asked again.
    case .answered(.calendar, false): return own(.pick(.none)) + [.close]
    case .choose("calendar", let id):
      state.ticked = ticked(state, now) == id ? "" : id
      return []
    case .tap("picked"):
      guard let ticked = ticked(state, now) else { return [] }
      state.ticked = nil
      return own(.pick(ticked == none ? .none : .calendar(ticked))) + own(.looked)
        + (page == .whereTodayWent ? [] : [.go(.whereTodayWent)])
    case .tap("no-calendar"): return own(.pick(.none)) + [.close]
    case .tap("which"): return [.go(.workCalendar)]
    case .tap("add"): return own(.looked) + [.go(.freeTime)]
    default: return []
    }
  }

  private static func own(_ command: DayCommand) -> [PageStep] {
    (try? OwnCommand(DayCommand.part, command)).map { [.send(.own($0))] } ?? []
  }
}
