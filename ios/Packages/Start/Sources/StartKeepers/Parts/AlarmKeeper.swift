import Alarm
import Foundation
import Promises
import SavedFiles
import Start

/// What someone chose about being woken, and what iPhone says it will ring. iPhone is asked each time
/// the pages are read, so a time that's changed and a yes in Settings both reach it.
@MainActor public final class AlarmKeeper: Keeper, MadePart {
  public let part = OwnKey<AlarmChoices>.alarm.id
  public var changed: () -> Void = {}
  private let alarms: (any AlarmPart)?
  private let file: AnswersFile<AlarmChoices>?
  private var choices: AlarmChoices?
  private var isRead = false
  /// Choices about one morning or a nap, made while the file couldn't be read. Kept over it, they'd be
  /// all that's left.
  private var waiting: [(command: AppCommand, at: Date)] = []
  /// One of them says what every morning is from here on, so iPhone may hear it without the file.
  private var isAboutEveryMorning = false

  private var held: (answer: AlarmsHeld, asOf: Date)?
  /// iPhone takes one off its list as it rings.
  private var rang: Date?
  private var asking: Task<Void, Never>?
  /// The newest reading that iPhone's alarms haven't been matched to.
  private var next: Snapshot?
  private var lastSeen: Date?
  /// A page waits to hear that iPhone was asked since.
  private var chosen: Date?

  public init(_ context: PartContext) {
    alarms = context.alarms
    file = context.kept.flatMap { AnswersFile(.alarm, kept: $0, files: context.files) }
  }

  // MARK: - What they chose

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    var own = OwnState()
    guard own.keepAlarm(command, at: now) else { return nil }
    chosen = now
    read()
    if !isRead, let file {
      waiting.append((command, now))
      isAboutEveryMorning = isAboutEveryMorning || command.isAboutEveryMorning
      // For the next opening, if this one ends before the file can be opened. Over one that's broken
      // only what says all of it is kept.
      if file.isUnseen || isAboutEveryMorning, let said = with(waiting) { file.keep(said) }
    } else {
      isRead = true
      keep([(command, now)])
    }
    // The time itself is the plan's.
    if case .plan = command { return nil }
    return .done
  }

  public func carryOut(_ command: OwnCommand) {}

  public func write(into own: inout OwnState) {
    read()
    own[.alarm] = with(waiting)
  }

  private func with(_ commands: [(command: AppCommand, at: Date)]) -> AlarmChoices? {
    var own = OwnState()
    own[.alarm] = choices
    for one in commands { _ = own.keepAlarm(one.command, at: one.at) }
    return own[.alarm]
  }

  private func keep(_ commands: [(command: AppCommand, at: Date)]) {
    guard let new = with(commands) else { return }
    choices = new
    file?.keep(new)
  }

  /// A file that can't be read yet is asked again, never taken for one that isn't there.
  private func read() {
    guard !isRead else { return }
    switch file?.read() {
    case .kept(let kept): choices = kept
    case .unread: return
    case .some(.none), nil: break
    }
    isRead = true
    if !waiting.isEmpty { keep(waiting) }
    waiting = []
    isAboutEveryMorning = false
  }

  // MARK: - What iPhone holds

  public func fill(_ snapshot: inout Snapshot) {
    write(into: &snapshot.own)
    if let held {
      snapshot.facts[.alarmsHeld] = Fact(held.answer, source: .told, asOf: held.asOf)
      // Changed in Settings since the app last asked.
      if held.answer.trouble == .notAllowed {
        snapshot.allowed[.alarms] = false
      } else if !held.answer.rings.isEmpty {
        snapshot.allowed[.alarms] = true
      }
    }
    // Without their choices the alarms already set are the best there is.
    guard isRead || isAboutEveryMorning, alarms != nil else { return }
    next = snapshot
    lastSeen = snapshot.now
    if asking == nil { asking = Task { [weak self] in await self?.ask() } }
  }

  /// One reading at a time, and always the newest.
  private func ask() async {
    while let alarms, let snapshot = next {
      next = nil
      let answer = await alarms.update(for: snapshot)
      guard !Task.isCancelled else { return }
      let isNew = held?.answer != answer
      rang = held?.answer.rings.last { $0 <= snapshot.now } ?? rang
      held = (answer, snapshot.now)
      let isAwaited = chosen.map { snapshot.now > $0 } ?? false
      if isAwaited { chosen = nil }
      if isNew || isAwaited { changed() }
    }
    asking = nil
  }

  public func settled() async { await asking?.value }

  /// The alarm closest to a moment, so the one that's ringing or the next, for whatever is quiet then.
  public func ring(near now: Date) -> Date? {
    ((held?.answer.rings ?? []) + [rang].compactMap { $0 })
      .min { abs($0.timeIntervalSince(now)) < abs($1.timeIntervalSince(now)) }
  }

  public func forget() async {
    asking?.cancel()
    asking = nil
    next = nil
    held = nil
    rang = nil
    chosen = nil
    choices = nil
    waiting = []
    isAboutEveryMorning = false
    isRead = false
    // With none seen, nothing was set since the app opened, and the list of what's kept has them.
    if let lastSeen { _ = await alarms?.deleteAll(at: lastSeen) }
  }
}

extension AppCommand {
  /// It says what every morning is from here on, so nothing kept before matters.
  fileprivate var isAboutEveryMorning: Bool {
    switch self {
    case .plan: true
    case .own(let own):
      if case .weekends = own.read(as: AlarmCommand.self, for: OwnKey<AlarmChoices>.alarm.id) {
        true
      } else {
        false
      }
    default: false
    }
  }
}
