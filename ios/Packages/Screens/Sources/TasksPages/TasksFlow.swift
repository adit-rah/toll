import Foundation
import Pages
import Promises
import Words

extension PageID {
  public static let tasks = PageID("tasks")
  /// The question by itself, with its two answers.
  public static let tasksAsk = PageID("tasks-ask")
  public static let tasksList = PageID("tasks-list")
  public static let taskTime = PageID("task-time")

  static let help = PageID("help")
}

/// Tomorrow's tasks: typed or said, then a list, with a time for any that want one.
public enum TasksFlow: Feature {
  public static let pages: [PageID] = [.tasks, .tasksList, .taskTime, .tasksAsk]

  public struct State: Sendable, Equatable {
    var draft = ""
    var isListening = false
    var heardNothing = false
    /// The task whose time is being chosen, and the time on the wheel.
    var chosen: UUID?
    var time: TimeOfDay?
  }

  static let usualTime = TimeOfDay(9)

  static let words = TasksWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    switch id {
    case .tasksList: list(now)
    case .taskTime: time(state, now)
    case .tasksAsk: ask(now)
    default: state.isListening ? listening(now) : typing(state, now)
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    case .type("words", let text):
      state.draft = text
      state.heardNothing = false
    case .tap("make"): return save(TaskList.items(in: state.draft), &state, now)
    case .tap("say"): return speak(&state, now)
    case .answered(.microphone, true), .answered(.speech, true):
      return speak(&state, now)
    case .tap("stop"): return [.stopListening]
    case .tap("type"):
      state.isListening = false
      return [.stopListening]
    case .heard(let text): return heard(text, &state, now)
    case .tap("done"): return [.close]
    case .tap("help"):
      // Nobody is left listening behind another page.
      let listening = state.isListening
      state.isListening = false
      return (listening ? [.stopListening] : []) + [.go(.help)]
    case .tap("write"): return [.go(.tasks)]
    case .tap("not-tonight"):
      return [.send(.answer(message: "write-tasks", .notNow)), .close]
    case .time("time", let time): state.time = time
    default: return timeTap(input, on: page, &state, now)
    }
    return []
  }

  // MARK: - Writing

  /// An id from when it was written and its place in the list, so no two share one.
  private static func id(_ index: Int, _ now: Snapshot) -> UUID {
    var bytes: uuid_t = (0, 0, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, 0)
    let at = now.now.timeIntervalSinceReferenceDate.bitPattern
    let place = UInt32(truncatingIfNeeded: now.tasks.count + index)
    withUnsafeMutableBytes(of: &bytes) { raw in
      withUnsafeBytes(of: at.littleEndian) { raw.copyBytes(from: $0) }
      withUnsafeBytes(of: place.littleEndian) {
        UnsafeMutableRawBufferPointer(rebasing: raw[12..<16]).copyBytes(from: $0)
      }
    }
    return UUID(uuid: bytes)
  }

  private static func save(_ items: [String], _ state: inout State, _ now: Snapshot) -> [PageStep] {
    guard !items.isEmpty else { return [] }
    state.draft = ""
    return items.enumerated().map {
      .send(.evening(.saveTask(id: id($0.offset, now), text: $0.element)))
    }
      + [.go(.tasksList)]
  }

  /// iPhone is asked for the microphone and then for speech, the first time each is needed.
  private static func speak(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    for question: SystemQuestion in [.microphone, .speech] {
      switch now.allowed[question] {
      case true?: continue
      case false?: return []
      case nil: return now.lock.isNight ? [] : [.ask(question)]
      }
    }
    state.isListening = true
    state.heardNothing = false
    return [.listen]
  }

  private static func heard(_ text: String, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    // After "Type instead", what was said so far goes into what they're typing.
    guard state.isListening else {
      state.draft = [state.draft, text].filter { !$0.isEmpty }.joined(separator: " ")
      return []
    }
    state.isListening = false
    let items = TaskList.items(in: text)
    state.heardNothing = items.isEmpty
    return save(items, &state, now)
  }

  // MARK: - The list and a task's time

  private static func tonights(_ now: Snapshot) -> [TomorrowsTask] {
    now.tasks.filter { $0.night == now.night }
  }

  private static func timeTap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if page == .tasksList, !now.lock.isNight, case .choose("task", let id) = input,
      let task = tonights(now).first(where: { $0.id.uuidString == id })
    {
      state.chosen = task.id
      state.time = task.time
      return [.go(.taskTime)]
    }
    guard page == .taskTime, let id = state.chosen else { return [] }
    switch input {
    case .tap("remind"):
      if now.allowed[.reminders] == nil { return now.lock.isNight ? [] : [.ask(.reminders)] }
      return remind(id, state, now)
    case .answered(.reminders, true): return remind(id, state, now)
    case .tap("no-reminder"): return [.send(.evening(.remind(id, nil))), .back]
    case .tap("delete"): return [.send(.evening(.deleteTask(id))), .back]
    default: return []
    }
  }

  private static func remind(_ id: UUID, _ state: State, _ now: Snapshot) -> [PageStep] {
    guard now.allowed[.reminders] != false else { return [] }
    return [.send(.evening(.remind(id, state.time ?? usualTime))), .back]
  }

  // MARK: - Pages

  /// A row, since it opens a page.
  private static var help: Part { .rows([Row("help", shared.callOrTextForHelp)]) }

  /// White goes on, and after the lock nothing is white: there the way on is a quiet block.
  private static func onward(
    _ id: String, _ label: Phrase, _ now: Snapshot, enabled: Bool = true
  ) -> (main: PageButton?, others: [PageButton]) {
    let night = now.lock.isNight
    let button = PageButton(id, label, night ? .quiet : .main, enabled: enabled)
    return night ? (nil, [button]) : (button, [])
  }

  private static func typing(_ state: State, _ now: Snapshot) -> Page {
    let saved = !TaskList.items(in: state.draft).isEmpty
    let make = onward("make", words.makeList, now, enabled: saved)
    // After the lock there's nothing to type into.
    if now.lock.isNight {
      return Page(
        .tasks, .list, wayOut: .close, title: shared.tomorrowsTasks, parts: [help],
        others: saved ? make.others : [])
    }
    let refused = now.allowed[.microphone] == false || now.allowed[.speech] == false
    var parts: [Part] = [
      .field(
        id: "words", value: state.draft, prompt: words.prompt, spoken: !refused, opensTyping: true)
    ]
    if state.heardNothing { parts.append(.note(words.heardNothing)) }
    if refused { parts.append(.note(words.cannotListen)) }
    if !refused {
      parts.append(
        .button(PageButton("say", words.sayInstead, .quiet, symbol: .microphone)))
    }
    // Where a thumb reaches, between the two and not in the top corner.
    parts.append(help)
    return Page(
      .tasks, .list, wayOut: .close, title: words.whatForTomorrow, parts: parts,
      main: make.main)
  }

  private static func listening(_ now: Snapshot) -> Page {
    let stop = onward("stop", words.stop, now)
    return Page(
      .tasks, .list, wayOut: .close, title: words.sayThem, lead: words.onThePhone,
      parts: [.listening(words.listening), help], main: stop.main,
      others: stop.others + [PageButton("type", words.typeInstead, .quiet)])
  }

  private static func ask(_ now: Snapshot) -> Page {
    // After the lock nothing is asked for.
    if now.lock.isNight {
      return Page(.tasksAsk, .view, wayOut: .close, title: shared.tomorrowsTasks, parts: [help])
    }
    return Page(
      .tasksAsk, .view, wayOut: .close, title: words.writeThemQuestion,
      main: PageButton("write", words.writeThem, .main),
      others: [PageButton("not-tonight", words.notTonight, .quiet)])
  }

  private static func list(_ now: Snapshot) -> Page {
    let night = now.lock.isNight
    let allTimed = tonights(now).allSatisfy { $0.time != nil }
    // After the lock they're only read.
    let rows = tonights(now).map { task in
      Row(task.id.uuidString, Phrase(task.text), end: .nothing(nil))
    }
    let done = onward("done", rows.isEmpty ? shared.done : words.saveTasks, now)
    return Page(
      .tasksList, .list, wayOut: .back, title: shared.tomorrowsTasks,
      lead: rows.isEmpty
        ? words.nothingYet
        : night ? nil : allTimed ? words.tomorrowMorning : words.tapForTime,
      parts: (rows.isEmpty ? [] : [night ? .rows(rows) : choices(now)]) + [help],
      main: done.main, others: done.others)
  }

  /// One that has a time is filled in.
  private static func choices(_ now: Snapshot) -> Part {
    let tasks = tonights(now)
    return .choices(
      id: "task",
      tasks.map { task in
        Choice(
          task.id.uuidString, Phrase(task.text),
          detail: task.time.map { Phrase(Format.time($0)) } ?? words.noTime)
      },
      chosen: Set(tasks.filter { $0.time != nil }.map(\.id.uuidString)), many: false)
  }

  private static func time(_ state: State, _ now: Snapshot) -> Page {
    let task = tonights(now).first { $0.id == state.chosen }
    guard let task, !now.lock.isNight else {
      return Page(.taskTime, .list, wayOut: .back, title: shared.tomorrowsTasks, parts: [help])
    }
    let off = now.allowed[.reminders] == false
    let picker = Part.timePicker(
      id: "time", name: words.reminderTime, value: state.time ?? usualTime)
    var others = [PageButton("delete", words.deleteTask, .delete)]
    if task.time != nil {
      others.insert(PageButton("no-reminder", words.noReminder, .quiet), at: 0)
    }
    return Page(
      .taskTime, .list, wayOut: .back, title: Phrase(task.text),
      parts: (off ? [.note(words.remindersOff)] : [picker]) + [help],
      main: off ? nil : PageButton("remind", words.addReminder, .main), others: others)
  }
}
