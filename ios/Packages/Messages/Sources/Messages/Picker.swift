import Foundation
import Promises

/// One card or one question a day, and often neither.
struct Picker {
  let messenger: Messenger

  init(_ messenger: Messenger) { self.messenger = messenger }

  /// The one queue: the order of `Recipe.all` is the order things wait in. Nothing about money is
  /// ever in it, and nothing is asked at night.
  func question(_ context: Context) -> ApprovedMessage? {
    guard mayAsk(context) else { return nil }
    let history = context.history
    let waiting = messenger.recipes.filter {
      $0.surfaces.contains(.question) && !history.answeredQuestions.contains($0.id)
    }
    // A card is only read, so it holds nothing back.
    if let today = history.today, today.day == context.day,
      messenger.recipe(for: today.id)?.surfaces.contains(.card) != true
    {
      return waiting.first { $0.id == today.id }.flatMap { open($0, context) }
    }
    if let until = history.questionsQuietUntil, context.now < until { return nil }
    return waiting.lazy.compactMap { open($0, context) }.first
  }

  private func mayAsk(_ context: Context) -> Bool {
    !context.isNight
  }

  private func open(_ recipe: Recipe, _ context: Context) -> ApprovedMessage? {
    let history = context.history
    // The first night and morning ask nothing, and days 2 to 5 only what the plan needs.
    if let started = history.started {
      let second = started.adding(1, in: context.calendar)
      if context.day < second || context.day == second && context.hour < 12 { return nil }
      let later = started.adding(Numbers.setupQuestionsLastDay, in: context.calendar)
      if context.day < later, !Recipe.firstDays.contains(recipe.id) { return nil }
    }
    guard
      history.today?.id == recipe.id
        || history.allows(
          recipe.id, everyDays: recipe.everyDays, at: context.now, calendar: context.calendar),
      let message = messenger.approved(recipe, context),
      message.message.shows.start <= context.now, context.now < message.message.shows.end,
      AskingOrder.allows(recipe.id, history.asked, context.asking),
      history.today?.id == recipe.id || hasRoomThisWeek(recipe, context),
      recipe.id != Recipe.healthCheck.id || somethingWaitsForHealth(context)
    else { return nil }
    return message
  }

  private func hasRoomThisWeek(_ recipe: Recipe, _ context: Context) -> Bool {
    guard recipe.countsInTheWeek, let started = context.history.started,
      context.day >= started.adding(Numbers.daysBeforeWeeklyCap, in: context.calendar)
    else { return true }
    let weekAgo = context.day.adding(-7, in: context.calendar)
    return context.history.questionDays.filter { $0 > weekAgo }.count < Numbers.questionsAWeek
  }

  /// Whether a card or a question would be on screen now if the health question were answered.
  private func somethingWaitsForHealth(_ context: Context) -> Bool {
    if messenger.planAsks(context.now) { return true }
    var answered = context
    answered.health = .clear
    return messenger.recipes.contains { recipe in
      guard recipe.surfaces.contains(.card) || recipe.surfaces.contains(.question),
        !recipe.topics.isDisjoint(with: Messenger.needsHealth),
        context.history.allows(
          recipe.id, everyDays: recipe.everyDays, at: context.now, calendar: context.calendar),
        messenger.approved(recipe, context) == nil,
        let message = messenger.approved(recipe, answered)?.message
      else { return false }
      return message.shows.start <= context.now && context.now < message.shows.end
    }
  }

  /// Safety, then whether it's possible, then whether it's worth interrupting for. No dice, so the
  /// same facts and history always give the same card.
  func card(_ context: Context, unlike line: Phrase?) -> ApprovedMessage? {
    guard !context.isNight else { return nil }
    let history = context.history
    let today = history.today.flatMap { $0.day == context.day ? $0.id : nil }
    let found = messenger.recipes.enumerated().compactMap {
      order, recipe -> (Double, Int, ApprovedMessage)? in
      guard recipe.surfaces.contains(.card), today == nil || today == recipe.id,
        today != nil
          || history.allows(
            recipe.id, everyDays: recipe.everyDays, at: context.now, calendar: context.calendar),
        let message = messenger.approved(recipe, context), message.message.title != line,
        message.message.shows.start <= context.now, context.now < message.message.shows.end
      else { return nil }
      let worth = worth(recipe.id, context)
      return worth > 0 || today != nil ? (worth, order, message) : nil
    }
    return found.max { ($0.0, -$0.1) < ($1.0, -$1.1) }?.2
  }

  /// The chance it's done, less the price of interrupting for nothing.
  private func worth(_ id: String, _ context: Context) -> Double {
    let kind = context.history.kinds[id] ?? .init()
    let done =
      (Numbers.priorDone * Numbers.priorWeight + Double(kind.done))
      / (Numbers.priorWeight + Double(kind.shown))
    var worth = done - Numbers.costOfIgnored * (1 - done)
    if let started = context.history.started,
      context.day < started.adding(Numbers.curiosityDays, in: context.calendar)
    {
      worth += Numbers.curiosity / Double(1 + kind.shown)
    }
    return worth
  }
}
