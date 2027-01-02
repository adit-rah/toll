import Pages
import Promises
import Words

extension PageID {
  public static let howSleepWorks = PageID("how-sleep-works")
  public static let helpWithSleep = PageID("help-with-sleep")
  // Drawn by other parts.
  static let yourPlan = PageID("your-plan")
  static let typeTimes = PageID("setup-times")
  static let cantSleep = PageID("cant-sleep")
  static let whatTheVoiceNames = PageID("voice-names")
  static let justTheLock = PageID("just-the-lock")
  static let doctorNotes = PageID("doctor-notes")
}

/// One day of sleep in up to 7 stops, at someone's own times, and where to find help.
public enum Learn: Feature {
  public static let pages: [PageID] = [.howSleepWorks, .helpWithSleep]

  public struct State: Equatable, Sendable {
    var stop = 0
  }

  static let words = LearnWords()
  static let help = HelpWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if id == .helpWithSleep { return helpPage(now) }
    // These are the day's times, and nothing at night gives a time to work out.
    if now.lock.isNight {
      return Page(
        id, .view, wayOut: .back, title: shared.howSleepWorks, lead: words.inTheMorning,
        parts: [.rows([Row("cant-sleep", shared.iCantSleep)])], flow: .learning)
    }
    func only(_ lead: Phrase, main: PageButton? = nil) -> Page {
      Page(
        id, .view, wayOut: .back, title: shared.howSleepWorks, lead: lead, main: main,
        flow: .learning)
    }
    switch now.planState {
    case .reading: return only(words.stillReading)
    case .unreadable: return only(words.cannotRead)
    case .notMade, .here: break
    }
    let stops = Stop.all(now)
    guard !stops.isEmpty else {
      return now.plan == nil
        ? only(words.needsTimes, main: PageButton("times", words.enterTimes, .main))
        : only(words.nothingLocks)
    }
    let at = min(state.stop, stops.count - 1)
    let isLast = at == stops.count - 1
    return stop(
      stops[at], id: id, now,
      progress: .progress(
        done: at + 1, of: stops.count, spoken: words.progress(at + 1, of: stops.count)),
      main: isLast
        ? PageButton("plan", words.seeMyPlan, .main) : PageButton("next", shared.next, .main),
      others: isLast ? [] : [PageButton("plan", words.skipToMyPlan)])
  }

  private static func stop(
    _ stop: Stop, id: PageID, _ now: Snapshot, progress: Part, main: PageButton,
    others: [PageButton]
  ) -> Page {
    var parts: [Part] = [
      .bigTime(above: stop.above, value: stop.value, below: nil, locked: false, opens: nil),
      .heading(stop.heading),
    ]
    parts += [stop.words, stop.last].compactMap { $0.map { .words($0) } }
    return Page(
      id, .view, wayOut: .back, title: shared.howSleepWorks, parts: parts + [progress], main: main,
      others: others, flow: .learning)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("next"):
      state.stop += 1
      return []
    case .tap("plan"): return [.go(.yourPlan)]
    case .tap("times"): return [.go(.typeTimes)]
    case .tap("cant-sleep"): return [.go(.cantSleep)]
    case .tap("voice"): return [.go(.whatTheVoiceNames)]
    case .tap("just-the-lock"): return [.go(.justTheLock)]
    case .tap("notes"): return now.lock.isNight ? [] : [.go(.doctorNotes)]
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    default: return []
    }
  }

  // MARK: - Help with sleep

  private static func helpPage(_ now: Snapshot) -> Page {
    // Someone who said yes to the health question isn't told to get up.
    let mayGetUp = !now.situation.contains(.healthCaution)
    var rows = [
      Row("cant-sleep", help.whatToDo), Row("voice", help.chooseVoice),
      Row("just-the-lock", help.justTheLock),
    ]
    // Notes for a doctor keep until morning.
    if !now.lock.isNight { rows.append(Row("notes", help.notes)) }
    return Page(
      .helpWithSleep, .list, wayOut: .back, title: shared.helpWithSleep,
      lead: help.notATreatment,
      parts: [.words(help.talkToADoctor)]
        + (mayGetUp ? [.words(help.getUp)] : []) + [.rows(rows)])
  }

  /// How many pages "How sleep works" has for them today.
  public static func pageCount(_ now: Snapshot) -> Int {
    now.planState == .reading || now.planState == .unreadable ? 0 : Stop.all(now).count
  }
}
