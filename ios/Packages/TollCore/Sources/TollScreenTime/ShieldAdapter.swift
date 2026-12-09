#if os(iOS)
  @preconcurrency import FamilyControls
  import Foundation
  @preconcurrency import ManagedSettings
  import TollCore

  /// ShieldPort on ManagedSettings: one store a block (D136), so a pause clears only its block's
  /// and an app another block holds stays blocked (iOS shields what any store shields). Stores go
  /// by the block's place in the state, `block.0` to `block.7`: every apply writes them all, so a
  /// deleted block leaves nothing behind, and a wake that can't read the state clears them all.
  /// A block's categories leave out the apps it keeps open (D140), in its own store only, so an
  /// app another block locks by name or by its category stays locked there.
  public struct ShieldAdapter: ShieldPort {
    public init() {}

    public func apply(_ plan: ShieldPlan) {
      let count = max(TollConfig.defaults.blocks.max, plan.stores.count)
      for index in 0..<count {
        let store = ManagedSettingsStore(named: .block(index))
        guard index < plan.stores.count, let data = plan.stores[index] else {
          store.clearAllSettings()
          continue
        }
        let selection = Blocklist.selection(from: data)
        let apps = selection.applicationTokens
        let sites = selection.webDomainTokens
        let categories = selection.categoryTokens
        let kept = Blocklist.selection(from: plan.keptOpen(index))
        store.shield.applications = apps.isEmpty ? nil : apps
        store.shield.webDomains = sites.isEmpty ? nil : sites
        store.shield.applicationCategories =
          categories.isEmpty ? nil : .specific(categories, except: kept.applicationTokens)
        store.shield.webDomainCategories =
          categories.isEmpty ? nil : .specific(categories, except: kept.webDomainTokens)
      }
      // Every block shared this store before D136. Cleared after the blocks' own are set, so the
      // upgrade leaves no shield in it and nothing is unblocked between the two.
      ManagedSettingsStore(named: .shared).clearAllSettings()
    }
  }

  /// A block's apps, stored as the picker's own encoding; only this glue reads it.
  public enum Blocklist {
    /// iOS refuses a shield of more than 50 apps and sites by name (spec §5).
    public static let platformMax = 50

    public static func selection(from data: Data?) -> FamilyActivitySelection {
      data.flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) }
        ?? FamilyActivitySelection()
    }

    public static func encode(_ selection: FamilyActivitySelection) -> Data? {
      try? JSONEncoder().encode(selection)
    }

    /// Apps and sites named one by one: what counts towards the limit (D29).
    public static func items(_ selection: FamilyActivitySelection) -> Int {
      selection.applicationTokens.count + selection.webDomainTokens.count
    }

    public static func isEmpty(_ selection: FamilyActivitySelection) -> Bool {
      items(selection) == 0 && selection.categoryTokens.isEmpty
    }

    /// Fills in a block's counts from its selection: the domain cannot open it.
    public static func counted(_ block: Block) -> Block {
      let selection = selection(from: block.apps)
      var block = block
      block.appCount = items(selection)
      block.categoryCount = selection.categoryTokens.count
      block.keptOpenCount = items(Self.selection(from: block.keptOpen))
      return block
    }

    /// The blocks whose selection names this app or site, directly or by its category. A block
    /// that keeps it open inside its category (D140) doesn't hold it, unless it names it too.
    /// Known only by its category (ShieldAction's category tap carries no app), the blocks that
    /// keep nothing open come first (`Block.holdingCategory`).
    public static func blocks(
      _ blocks: [Block], containing app: ApplicationToken?, category: ActivityCategoryToken?,
      site: WebDomainToken? = nil
    ) -> [Block] {
      let naming = blocks.filter { block in
        let selection = selection(from: block.apps)
        if let app, selection.applicationTokens.contains(app) { return true }
        if let site, selection.webDomainTokens.contains(site) { return true }
        let kept = Self.selection(from: block.keepsOpen)
        if let app, kept.applicationTokens.contains(app) { return false }
        if let site, kept.webDomainTokens.contains(site) { return false }
        if let category, selection.categoryTokens.contains(category) { return true }
        return false
      }
      return app == nil && site == nil && category != nil
        ? Block.holdingCategory(naming) : naming
    }
  }
#endif
