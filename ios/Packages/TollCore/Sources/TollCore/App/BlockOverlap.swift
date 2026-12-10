import Foundation

/// Apps on two blocks whose hours overlap (D142). While both are on, a pause of either can't open
/// them, since the other still locks them. The block editor says so where the overlap is made; the
/// apps themselves are compared by the Screen Time adapter, which alone can read them.
public enum BlockOverlap {
  /// The other blocks that are on in some of the same hours as `draft`, as each would be saved
  /// (an edit held for a block's end counts, a held delete doesn't). The night's hours are its
  /// lock's, with the minutes before and after sleep. None while `draft` is off.
  public static func others(_ draft: Block, in state: DuskState) -> [Block] {
    guard draft.isOn else { return [] }
    let mine = state.locking(draft).schedule
    return state.blocks.compactMap { block -> Block? in
      guard block.id != draft.id else { return nil }
      switch state.pending[block.id] {
      case .delete?: return nil
      case .save(let held)?: return held
      case nil: return block
      }
    }
    .filter { $0.isOn && overlap(mine, state.locking($0).schedule) }
  }

  /// Whether two weekly schedules share a minute of the week. A rule's window starts on its days
  /// and may run into the next; Sunday's runs into Monday.
  public static func overlap(_ a: WeeklySchedule, _ b: WeeklySchedule) -> Bool {
    let others = minutes(b)
    return minutes(a).contains { one in
      others.contains { two in
        (two.start - one.start + week) % week < one.length
          || (one.start - two.start + week) % week < two.length
      }
    }
  }

  /// What of the draft's choice other blocks also name, counted by the Screen Time adapter
  /// (`Blocklist.shared`): apps and sites, and whole categories apart.
  public struct Shared: Equatable, Sendable {
    public var apps: Int
    public var categories: Int
    public var blocks: [Block]

    public init(apps: Int, categories: Int, blocks: [Block]) {
      self.apps = apps
      self.categories = categories
      self.blocks = blocks
    }
  }

  /// The editor's note, the night named last. Nil when nothing is shared.
  public static func note(_ shared: Shared) -> String? {
    guard shared.apps + shared.categories > 0, !shared.blocks.isEmpty else { return nil }
    let names =
      shared.blocks.filter { !$0.isSleep }.map(\.name)
      + (shared.blocks.contains(where: \.isSleep) ? [Copy.Shield.yourNight] : [])
    return Copy.Blocks.shared(apps: shared.apps, categories: shared.categories, on: names)
  }

  private static let week = 7 * 1440

  /// Each occurrence as its start in minutes from Monday 00:00 and its length.
  private static func minutes(_ schedule: WeeklySchedule) -> [(start: Int, length: Int)] {
    schedule.rules.flatMap { rule in
      rule.days.map { day in
        (
          start: (day.rawValue - 1) * 1440 + rule.window.start.minuteOfDay,
          length: rule.window.minutes
        )
      }
    }
    .filter { $0.length > 0 }
  }
}
