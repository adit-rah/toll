#if os(iOS)
  @preconcurrency import FamilyControls
  import Foundation
  @preconcurrency import ManagedSettings
  import LockOnPhone
  import TollCore

  extension Blocklist {
    /// Of `selection`'s apps and sites, and its categories, how many `blocks` also name, and the
    /// blocks that do (D142). By name only: tokens don't say which category an app is in, so an
    /// app named here inside a category another block locks isn't counted. A kept-open app (D140)
    /// is never one: a block keeps open only apps it doesn't name. `selections`: each block's,
    /// decoded once by the caller.
    public static func shared(
      _ selection: FamilyActivitySelection, with blocks: [Block],
      selections: [BlockID: FamilyActivitySelection]
    ) -> BlockOverlap.Shared {
      var apps = Set<ApplicationToken>()
      var sites = Set<WebDomainToken>()
      var categories = Set<ActivityCategoryToken>()
      var holding: [Block] = []
      for block in blocks {
        let other = selections[block.id] ?? Self.selection(from: block.apps)
        let named = (
          selection.applicationTokens.intersection(other.applicationTokens),
          selection.webDomainTokens.intersection(other.webDomainTokens),
          selection.categoryTokens.intersection(other.categoryTokens)
        )
        guard !named.0.isEmpty || !named.1.isEmpty || !named.2.isEmpty else { continue }
        apps.formUnion(named.0)
        sites.formUnion(named.1)
        categories.formUnion(named.2)
        holding.append(block)
      }
      return BlockOverlap.Shared(
        apps: apps.count + sites.count, categories: categories.count, blocks: holding)
    }
  }
#endif
