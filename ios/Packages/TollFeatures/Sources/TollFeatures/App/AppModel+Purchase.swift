import Foundation
import TollCore
import TollData
import TollUI

/// Legacy Edition and Monthly (D163): what StoreKit says goes into the state through one command,
/// and only when it changes something.
extension AppModel {
  /// At every launch, a relaunch by a region event too: Monthly renews without Dusk opening, and
  /// the extensions go by the copy the app keeps (D163). Transaction updates, and a background
  /// refresh iOS runs now and then, read it again.
  func startStore() {
    Task {
      await Purchase.watch { [weak self] reading in await self?.apply(reading) }
    }
    Task { apply(await Purchase.read()) }
    StoreRefresh.register { [weak self] in
      guard let self else { return }
      apply(await Purchase.read())
    }
    readPrices()
  }

  /// StoreKit's answer, sent when it changes what's kept: launch, foreground and every
  /// transaction update ask, and most times nothing changed.
  func apply(_ reading: StoreReading) {
    var next = state
    Engine.apply(.store(reading), to: &next, now: now, calendar: .current, config: config)
    guard next.trial != state.trial else { return }
    send(.entitlement, [.store(reading)])
  }

  func readPrices() {
    Task {
      if case .success(let found) = await Purchase.prices() {
        prices.legacy = found.legacy ?? prices.legacy
        prices.monthly = found.monthly ?? prices.monthly
        prices.period = found.period ?? prices.period
      }
    }
  }

  /// Opened before the App Store gave a price (D34), the prices are asked for again first: they
  /// show before Apple's sheet does, and a second empty answer is said as one rather than as a
  /// payment problem.
  func buy(_ product: StoreProduct) async -> PurchaseOutcome {
    if prices[product] == nil {
      switch await Purchase.prices() {
      case .success(let found) where found[product] != nil:
        prices.legacy = found.legacy ?? prices.legacy
        prices.monthly = found.monthly ?? prices.monthly
        prices.period = found.period ?? prices.period
      case .success:
        let problem = StoreProblem(stage: .lookup)
        note(problem)
        return .problem(problem)
      case .failure(let problem):
        note(problem)
        return .problem(problem)
      }
    }
    let (outcome, bought) = await Purchase.buy(product)
    if outcome.succeeded { Haptics.success() }
    switch outcome {
    case .purchased:
      var reading = await Purchase.read()
      if let bought { reading.add(bought) }
      apply(reading)
    case .problem(let problem): note(problem)
    case .cancelled, .pending: break
    }
    return outcome
  }

  func restore() async -> RestoreOutcome {
    let (reading, sync) = await Purchase.restore()
    if case .failed(let problem) = sync { note(problem) }
    apply(reading)
    let outcome = RestoreOutcome(found: reading.found(now: now, config: config), sync: sync)
    if outcome.succeeded { Haptics.success() }
    return outcome
  }

  /// Apple's sheet for Monthly; what the person did there is read as it closes.
  func manageSubscriptions() async {
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    await Purchase.manageSubscriptions()
    apply(await Purchase.read())
  }

  /// Off because Dusk couldn't check Monthly (D163): ask StoreKit again now.
  func checkStore() async {
    apply(await Purchase.read())
    if !prices.complete { readPrices() }
  }

  /// Testing only: StoreKit's words into the activity log, on this phone alone.
  func note(_ problem: StoreProblem) {
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    let log = StoreLog()
    log.append(StoreNote(at: Date(), problem: problem))
    storeNotes = log.read()
  }

  /// "Night 5 of 7 free." during the trial; nil once paid for or over (D33, D163).
  func trialNight(now: Date) -> Int? {
    guard !state.trial.paid(at: now, config: config), let start = state.trial.start else {
      return nil
    }
    return Trial.night(
      since: start, now: now, sleep: state.sleepBlock?.schedule, calendar: .current, config: config,
      off: state.offs, skipped: state.trial.skipped)
  }

  /// What Settings says about paying (`PlanSnapshot`).
  func plan(now: Date) -> PlanSnapshot {
    PlanSnapshot(state: state, prices: prices, now: now, calendar: .current, config: config)
  }
}
