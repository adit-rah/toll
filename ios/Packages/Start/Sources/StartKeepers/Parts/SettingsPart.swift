import Foundation
import Promises
import SavedFiles
import SettingsPages
import Start

/// What the settings pages ask for that no other part does: the home screen's order, the day someone is
/// back, their city, and what they said, each to be seen, corrected and deleted.
@MainActor public final class SettingsPart: Keeper, MadePart {
  /// What only the app can do for these pages. With a nil one nothing is promised: its command fails,
  /// and its switches aren't shown.
  public struct Hands {
    public var notYet: Set<NotYet>
    /// The switches that are off, by name, and the way to turn one.
    public var switches: (off: () -> Set<String>, turn: (MessageSwitch, _ on: Bool) -> Void)?
    /// They've read how deleting ended.
    public var understood: (() -> Void)?

    /// Home doesn't read the order yet, and nothing sets an alarm.
    public static let notYetToday: Set<NotYet> = [
      .homeScreen, .homePart(.thisWeek), .homePart(.test), .alarms, .asking(.calendar),
      .asking(.location),
    ]

    /// What the settings pages leave out, so that nothing on them does nothing.
    public var hides: Set<NotYet> {
      notYet.union(switches == nil ? MessageSwitch.allCases.map(NotYet.message) : [])
    }

    public init(
      notYet: Set<NotYet> = notYetToday,
      switches: (off: () -> Set<String>, turn: (MessageSwitch, _ on: Bool) -> Void)? = nil,
      understood: (() -> Void)? = nil
    ) {
      self.notYet = notYet
      self.switches = switches
      self.understood = understood
    }
  }

  private typealias Edit = (inout SettingsKept) -> Void

  public let part = SettingsCommand.part
  public var changed: () -> Void = {}
  private let hands: Hands
  private let file: AnswersFile<SettingsKept>?
  private var kept = SettingsKept()
  private var isRead = false
  /// Made before the file could be read, to be made again on what's in it.
  private var waiting: [Edit] = []
  /// Something was deleted and the file may still have it.
  private var isOwed = false

  public convenience init(_ context: PartContext) { self.init(context, hands: Hands()) }

  public init(_ context: PartContext, hands: Hands) {
    file = context.kept.flatMap { AnswersFile(.choices, kept: $0, disk: context.disk) }
    self.hands = hands
  }

  /// What the day someone said they'd be back asks for, each time the app comes to the front.
  public static func owed(_ now: Snapshot) -> [PageStep] { Return.due(now).map(PageStep.send) }

  // MARK: What the pages are shown

  public func fill(_ snapshot: inout Snapshot) {
    read()
    if isOwed { keepOnlyWhatIsHeld() }
    write(into: &snapshot.own)
    kept.show(in: &snapshot)
  }

  public func write(into own: inout OwnState) {
    own.hideInSettings(hands.hides)
    own[.switchedOff] = hands.switches?.off()
    own[.homeOrder] = kept.home
    own[.back] = kept.back
    own[.told] = kept.told
  }

  // MARK: What someone does

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    switch command {
    case .own(let asked) where asked.part == part:
      return asked.read(as: SettingsCommand.self, for: part).flatMap { take($0, at: now) }
    case .window(.setSky(let place)):
      change { $0.sky = place }
      return .done
    // Noted as they pass. The plan takes them.
    case .plan(let command):
      note(command)
      return nil
    default: return nil
    }
  }

  /// The host comes in above, with the time.
  public func carryOut(_ command: OwnCommand) {}

  private func take(_ command: SettingsCommand, at now: Date) -> PartAnswer? {
    switch command {
    case .home(let order): change { $0.home = order }
    case .back(let night): change { $0.back = night }
    case .set(_, .sky(let place)): change { $0.sky = place }
    case .set(let fact, let value):
      change {
        $0.said[fact] = .init(value: value, at: now)
        $0.forgotten[fact] = nil
      }
    case .forget(let fact): forget(fact, at: now)
    case .turn(let which, let on):
      guard let switches = hands.switches else { return nil }
      switches.turn(which, on)
    case .understood:
      guard let understood = hands.understood else { return nil }
      understood()
    // Nothing writes their nights there yet.
    case .copyNights: return nil
    }
    return .done
  }

  private func forget(_ fact: String, at now: Date) {
    remove {
      if fact == "sky" {
        $0.sky = nil
      } else if fact.hasPrefix("told.") {
        $0.told[String(fact.dropFirst("told.".count))] = nil
      } else {
        $0.said[fact] = nil
        $0.forgotten[fact] = now
      }
    }
  }

  private func note(_ command: PlanCommand) {
    switch command {
    // The plan alone keeps what was said about their health.
    case .told(PlanQuestion.health.rawValue, _), .told(PlanQuestion.healthSigns.rawValue, _): break
    case .told(let question, let answers) where answers.isEmpty:
      remove { $0.told[question] = nil }
    case .told(let question, let answers): change { $0.told[question] = answers }
    case .set(.troubleSleeping, false):
      remove { $0.told[PlanQuestion.troubleHowOften.rawValue] = nil }
    case .forgetEverything: remove { $0.told = [:] }
    default: break
    }
  }

  public func forget() {
    kept = SettingsKept()
    isRead = false
    waiting = []
    isOwed = false
  }

  // MARK: The file

  private func change(_ edit: @escaping Edit) {
    guard hold(edit), let file else { return }
    if !isRead { replace(or: edit) }
    guard isRead else { return }
    if isOwed { keepOnlyWhatIsHeld() } else { file.keep(kept) }
  }

  /// What was there is gone from the phone, not only out of use.
  private func remove(_ edit: @escaping Edit) {
    let wasRead = isRead
    // Unread, it may well hold what's to go.
    guard hold(edit) || !wasRead else { return }
    isOwed = true
    if !isRead { replace(or: edit) }
    keepOnlyWhatIsHeld()
  }

  /// A broken file is put aside, and nothing in it is to come. A shut one still has everything, so the
  /// edit waits for it.
  private func replace(or edit: @escaping Edit) {
    if file?.keep(kept) == true { settle() } else { waiting.append(edit) }
  }

  /// False when that's how it was.
  private func hold(_ edit: Edit) -> Bool {
    read()
    let before = kept
    edit(&kept)
    return kept != before
  }

  private func keepOnlyWhatIsHeld() {
    guard isRead, let file else { return }
    isOwed = !file.keepOnly(kept)
  }

  /// Again until it can be read, so that a file that's shut is never taken for none.
  private func read() {
    guard !isRead, let file else { return }
    switch file.read() {
    case .none: settle()
    case .kept(let held):
      kept = held
      for edit in waiting { edit(&kept) }
      let isNew = !waiting.isEmpty
      settle()
      if isNew, !isOwed { file.keep(kept) }
    case .unread: break
    }
  }

  private func settle() {
    isRead = true
    waiting = []
  }
}
