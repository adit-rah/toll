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
  private let health: @Sendable () -> HealthAnswer
  /// Whether the plan is holding an earlier lock back until the health question is answered.
  let planAsks: @Sendable (Date) -> Bool

  /// `calendar` is only for answers, which arrive without a snapshot. `save` is called after every
  /// change to the history; a reader that couldn't read the file passes one that does nothing.
  /// The health question's rule is the plan's: it's asked here, never worked out again.
  public convenience init(
    appName: String, plan: any PlanPart, history: History = .init(),
    calendar: @escaping @Sendable () -> Calendar,
    save: @escaping @Sendable (History) -> Void = { _ in }
  ) {
    self.init(
      appName: appName, health: { plan.healthAnswer() },
      planAsks: { plan.questions(at: $0).contains(.health) }, history: history,
      calendar: calendar, save: save)
  }

  init(
    appName: String, health: @escaping @Sendable () -> HealthAnswer,
    planAsks: @escaping @Sendable (Date) -> Bool = { _ in false }, history: History = .init(),
    calendar: @escaping @Sendable () -> Calendar,
    save: @escaping @Sendable (History) -> Void = { _ in }
  ) {
    words = Words(appName: appName)
    kept = Mutex(history)
    recipes = Recipe.all
    self.health = health
    self.planAsks = planAsks
    self.calendar = calendar
    saved = save
  }

  public var history: History { kept.withLock { $0 } }

  @discardableResult
  func change<T>(_ edit: (inout History) -> T) -> T {
    // Saved before the next change can start, or an older one could be written last.
    kept.withLock { history in
      let before = history
      let result = edit(&history)
      if history != before { saved(history) }
      return result
    }
  }

  /// Settings, setup and the app's own visits.
  public func update(_ edit: (inout History) -> Void) { change(edit) }

  public func began(on night: Night) {
    change { if $0.started == nil { $0.started = night } }
  }

  func context(_ snapshot: Snapshot, event: FriendEvent? = nil) -> Context {
    var context = Context(snapshot, history, words, health: health(), event: event)
    context.lostHealth = context.health == .careful && planAsks(snapshot.now)
    return context
  }

  /// A recipe's message for this moment, if the switches and the safety check let it through.
  func approved(_ recipe: Recipe, _ context: Context) -> ApprovedMessage? {
    guard !context.history.hasSwitchedOff(recipe), let message = recipe.message(in: context)
    else { return nil }
    // Nothing that asks, offers or sells after the lock time, whatever a recipe says.
    if !message.topics.isDisjoint(with: Self.neverAtNight) {
      let at = max(context.now, message.shows.start)
      if at == context.now ? context.isNight : context.isNight(at) { return nil }
    }
    var situation = context.situation
    // Until the health question is answered, what a "yes" would stop is held back.
    if !context.health.mayOfferEarlierNapOrTest, !message.topics.isDisjoint(with: Self.needsHealth)
    {
      situation.insert(.healthCaution)
    }
    // Careful keeps to the lock, and this is how that ends.
    if context.lostHealth, recipe.id == Recipe.healthCheck.id { situation.remove(.justTheLock) }
    guard let approved = safety.check(message, for: situation, at: context.now) else { return nil }
    // Nothing anyone answers quiets a fault of the lock or the driving warning.
    let said = approved.message
    if Self.takesFewer(said.topics),
      context.history.holds(
        said.id, at: max(context.now, said.shows.start), calendar: context.calendar)
    {
      return nil
    }
    return approved
  }

  static let neverAtNight: Set<Message.Topic> = [
    .question, .suggestion, .windows, .test, .planChange, .earlierLock,
  ]
  /// The lock's faults and the driving warning come as often whatever anyone says.
  static func takesFewer(_ topics: Set<Message.Topic>) -> Bool {
    topics.isDisjoint(with: [.lockFault, .driving])
  }

  static let needsHealth: Set<Message.Topic> = [.earlierLock, .nap, .test, .getUp]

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

  public func switchedOff() -> Set<String> {
    Set(history.off.subtracting([.onlyiPhone]).map(\.rawValue))
  }

  public func heard(_ command: AppCommand, at now: Date) async {
    if case .turn(let name, let on) = command {
      guard let which = Recipe.OffSwitch(rawValue: name), which != .onlyiPhone else { return }
      return change { $0.turn(which, on: on) }
    }
    let said: (String, Answer)? =
      switch command {
      case .answer(let id, let answer): (id, answer)
      case .evening(.freeTimeWas): ("free-time-spent", .yes)
      // Keeping the usual time answers this offer. It isn't a no to offers.
      case .plan(.answer(_, let yes)): ("offer", yes ? .yes : .notNow)
      case .plan(.told(let question, _)):
        recipes.map(\.id).first { $0 == "ask-\(question)" }.map { ($0, .yes) }
      case .friends(.answerTurnIn(let friend, let yes)):
        ("turn-in.\(friend.uuidString)", yes ? .yes : .notNow)
      default: nil
      }
    if let (id, answer) = said { await answered(id, answer, at: now) }
  }

  /// A card or a question came on screen. It's the only one today.
  public func shown(_ id: Message.ID, at now: Date) {
    let day = Context.date(of: now, calendar())
    // A friend's note takes no card's place, and a gift that has been seen stops waiting.
    if recipe(for: id)?.surfaces.contains(.friend) == true {
      return change { $0.gifts.removeAll { "gift.\($0.friend.id.uuidString)" == id } }
    }
    settleCard(before: day)
    change {
      guard $0.today?.id != id || $0.today?.day != day else { return }
      // From when someone could see it, answered or not. Being picked isn't being asked.
      $0.noteAsked(id, on: day)
      if recipe(for: id)?.countsInTheWeek == true {
        let weekAgo = day.adding(-7, in: calendar())
        $0.questionDays = $0.questionDays.filter { $0 > weekAgo } + [day]
      }
      $0.today = .init(day: day, id: id)
      $0.record(shown: id, at: now)
    }
  }

  /// A card shown on an earlier day and never touched counts as ignored, so it shows less.
  func settleCard(before day: Night) {
    guard let today = history.today, today.day < day, today.settled != true,
      recipe(for: today.id)?.surfaces.contains(.card) == true
    else { return }
    change {
      $0.today?.settled = true
      let kind = $0.kinds[today.id]
      if let answered = kind?.answeredAt, answered >= kind?.lastShown ?? answered { return }
      $0.record(.ignored, to: today.id, at: kind?.lastShown ?? .distantPast, calendar: calendar())
    }
  }

  public func answered(_ id: Message.ID, _ answer: Answer, at now: Date) async {
    // The page with an offer on it doesn't know which one: it's today's, and all of them wait.
    let offers = id == "offer" ? recipes.map(\.id).filter { $0.hasPrefix("offer-") } : []
    var id = id
    if let shown = history.today?.id, offers.contains(shown) { id = shown }
    // Setup's last question: whether we may ask about the app in a week.
    if id == "ask-invite" { return change { $0.askYes = answer == .yes ? now : nil } }
    let recipe = self.recipe(for: id)
    if answer == .fewer, let recipe, !Self.takesFewer(recipe.topics) { return }
    let holds = answer == .yes || answer == .notNow || answer == .no
    // A page and the app may both pass the same tap on. It counts once.
    if holds, history.holds(id, at: now, calendar: calendar()) { return }
    let isQuestion = recipe?.surfaces.contains(.question) == true
    // Its page answers for the notification and for home alike.
    let isDaily =
      isQuestion || recipe?.surfaces.contains(.card) == true || id == Recipe.askAbout.id
    let day = Context.date(of: now, calendar())
    change {
      if holds {
        for each in offers + [id] { $0.held[each] = now }
        // Answered before it came up on the home screen, it was still the day's one.
        if isDaily, $0.today?.day != day { $0.today = .init(day: day, id: id, settled: true) }
      }
    }
    change {
      $0.record(answer, to: id, at: now, calendar: calendar())
      guard isQuestion, answer != .fewer else { return }
      let isNewNo = AskingOrder.all.contains(id) && (answer == .no || answer == .notNow)
      if isNewNo { $0.noteNo(id, on: day) }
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
        // And a no to a new one is for a while.
        if recipe?.everyDays == nil, !isNewNo { $0.answeredQuestions.insert(id) }
      }
    }
  }
}
