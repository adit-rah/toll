import Foundation
import Promises
import SafetyCheck
import Synchronization

/// Decides what to say. The app and the widget both ask it, so they always say the same thing.
public final class Messenger: MessagePart {
  private let kept: Mutex<History>
  private let saved: @Sendable (History) -> Void
  let words: Words
  let calendar: @Sendable () -> Calendar
  let recipes: [Recipe]
  private let safety = SafetyCheck()

  /// `calendar` is only for answers, which arrive without a snapshot. `save` is called after every
  /// change to the history; a reader that couldn't read the file passes one that does nothing.
  public init(
    appName: String, history: History = .init(), recipes: [Recipe] = Recipe.all,
    calendar: @escaping @Sendable () -> Calendar,
    save: @escaping @Sendable (History) -> Void = { _ in }
  ) {
    words = Words(appName: appName)
    kept = Mutex(history)
    self.recipes = recipes
    self.calendar = calendar
    saved = save
  }

  public var history: History { kept.withLock { $0 } }

  @discardableResult
  func change<T>(_ edit: (inout History) -> T) -> T {
    let (result, after, changed) = kept.withLock { history in
      let before = history
      let result = edit(&history)
      return (result, history, history != before)
    }
    if changed { saved(after) }
    return result
  }

  /// Settings, setup and the app's own visits.
  public func update(_ edit: (inout History) -> Void) { change(edit) }

  func context(_ snapshot: Snapshot, event: FriendEvent? = nil) -> Context {
    Context(snapshot, history, words, event: event)
  }

  /// A recipe's message for this moment, if the switches and the safety check let it through.
  func approved(_ recipe: Recipe, _ context: Context) -> ApprovedMessage? {
    let off = context.history.off
    guard !off.contains(recipe.off),
      !(recipe.surfaces.contains(.friend) && off.contains(.friendNotes)),
      let message = recipe.message(in: context)
    else { return nil }
    // Nothing that asks, offers or sells after the lock time, whatever a recipe says.
    let at = max(context.now, message.shows.start)
    let night = at == context.now ? context.isNight : context.isNight(at)
    if night, !message.topics.isDisjoint(with: Self.neverAtNight) { return nil }
    return safety.check(message, for: context.situation, at: context.now)
  }

  private static let neverAtNight: Set<Message.Topic> = [
    .question, .suggestion, .windows, .test, .planChange, .earlierLock,
  ]

  func recipe(for id: Message.ID) -> Recipe? {
    recipes.first { id == $0.id || id.hasPrefix("\($0.id).") }
  }

  /// The first by rank, then by the order of the list, among those true right now.
  private func best(_ surface: Recipe.Surface, _ context: Context) -> ApprovedMessage? {
    let found = recipes.enumerated().compactMap { order, recipe -> (Int, ApprovedMessage)? in
      guard recipe.surfaces.contains(surface), let message = approved(recipe, context),
        message.message.shows.start <= context.now, context.now < message.message.shows.end
      else { return nil }
      return (order, message)
    }
    return found.min { ($0.1.message.rank, $0.0) < ($1.1.message.rank, $1.0) }?.1
  }

  public func message(for snapshot: Snapshot) -> ApprovedMessage? {
    best(.line, context(snapshot))
  }

  public func question(for snapshot: Snapshot) -> ApprovedMessage? {
    Picker(self).question(context(snapshot))
  }

  /// The home screen's card, when no question is waiting.
  public func card(for snapshot: Snapshot) -> ApprovedMessage? {
    let context = context(snapshot)
    let picker = Picker(self)
    guard picker.question(context) == nil else { return nil }
    // Never the same thing twice on one page.
    return picker.card(context, unlike: best(.line, context)?.message.title)
  }

  /// A card or a question came on screen. It's the only one today.
  public func shown(_ id: Message.ID, at now: Date) {
    let day = Context.date(of: now, calendar())
    change {
      guard $0.today?.id != id || $0.today?.day != day else { return }
      $0.today = .init(day: day, id: id)
      $0.record(shown: id, at: now)
    }
  }

  public func answered(_ id: Message.ID, _ answer: Answer, at now: Date) async {
    let isQuestion = recipe(for: id)?.surfaces.contains(.question) == true
    change {
      $0.record(answer, to: id, at: now, calendar: calendar())
      guard isQuestion else { return }
      if answer == .notNow || answer == .ignored {
        $0.skipsInARow += 1
        if $0.skipsInARow >= Numbers.skipsBeforeQuiet {
          $0.questionsQuietUntil = calendar().date(
            byAdding: .day, value: Numbers.questionQuietDays, to: now)
          $0.skipsInARow = 0
        }
      } else {
        $0.skipsInARow = 0
        // One that comes round again is not crossed off for good.
        if recipe(for: id)?.everyDays == nil { $0.answeredQuestions.insert(id) }
      }
    }
  }
}
