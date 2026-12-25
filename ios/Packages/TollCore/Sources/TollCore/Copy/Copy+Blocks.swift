import Foundation

extension Copy {
  /// Blocks and the block editor (the design canvas; decisions D29).
  public enum Blocks {
    /// At the end of the editor (D142): some of this block's apps are on another block whose hours
    /// overlap, where a pause of either can't open them. Apps (sites among them) and whole
    /// categories are counted apart.
    public static func shared(apps: Int, categories: Int, on names: [String]) -> String {
      let total = apps + categories
      let what =
        switch (apps, categories) {
        case (_, 0): "\(apps) of the apps you chose"
        case (0, _): "\(categories) of the categories you chose"
        default:
          "\(apps) \(apps == 1 ? "app" : "apps") and \(categories) "
            + "\(categories == 1 ? "category" : "categories") you chose"
        }
      let verb = total == 1 ? "is" : "are"
      let them = total == 1 ? "it" : "them"
      let both = names.count == 1 ? "both are" : "more than one is"
      return "\(what) \(verb) also on \(list(names)). A pause can't open \(them) while \(both) on."
    }

    public static func kindName(_ kind: Block.Kind) -> String {
      switch kind {
      case .sleep: night
      case .study: "Study"
      case .work: "Work"
      case .gym: "Gym"
      case .other: "Other"
      }
    }
    /// The night's block is the user's nights, never a block called "Sleep" (D68).
    public static let night = "Night"
    public static let apps = "Apps to lock"
    public static let on = "On"
  }
}
