import FamilyControls
import Foundation
import LockInApp
import ManagedSettings
import Promises
import Start

/// Asks iPhone for the chosen apps' names at each opening, and tells the lock the ones that changed.
/// It reads the lock's file and calls Screen Time, so it waits for the first page.
enum AppsAgain {
  static func read() async {
    let lock = LockHere.app(phone: nil)
    let book = lock.book
    let daytime = book.daytimeChoices.map { (id: UUID?.some($0.id), apps: $0.apps) }
    for held in [(id: UUID?.none, apps: book.nightChoice)] + daytime {
      guard let apps = renamed(held.apps) else { continue }
      _ = await lock.send(.refresh(apps, for: held.id), at: Date())
    }
  }

  /// Nil when there's nothing to tell, which includes a refresh iPhone refused.
  private static func renamed(_ held: AppChoice) -> AppChoice? {
    guard held.data != nil else { return nil }
    let old = held.forPicker
    let oldOpen = AppChoice(data: held.keptOpen).forPicker
    var chosen = old
    var open = oldOpen
    refresh(&chosen)
    refresh(&open)
    let isNew =
      NewNames.areWorthTelling(
        [old.applicationTokens, oldOpen.applicationTokens],
        [chosen.applicationTokens, open.applicationTokens])
      || NewNames.areWorthTelling([old.categoryTokens], [chosen.categoryTokens])
      || NewNames.areWorthTelling([old.webDomainTokens], [chosen.webDomainTokens])
    return isNew ? AppChoice(chosen, keptOpen: held.keptOpen == nil ? nil : open) : nil
  }

  private static func refresh(_ selection: inout FamilyActivitySelection) {
    var apps = Array(selection.applicationTokens)
    var groups = Array(selection.categoryTokens)
    var sites = Array(selection.webDomainTokens)
    // Each on its own: one that's refused keeps the names it had.
    if !apps.isEmpty, (try? ManagedSettingsStore.refresh(&apps)) != nil {
      selection.applicationTokens = Set(apps)
    }
    if !groups.isEmpty, (try? ManagedSettingsStore.refresh(&groups)) != nil {
      selection.categoryTokens = Set(groups)
    }
    if !sites.isEmpty, (try? ManagedSettingsStore.refresh(&sites)) != nil {
      selection.webDomainTokens = Set(sites)
    }
  }
}
