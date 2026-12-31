import Pages
import Promises

/// What keeps the things people tap where a thumb gets to them.
public enum Reach {
  /// Buttons someone could only get to in a top corner. A tab's own page may keep one small button
  /// there for what can wait.
  public static func onlyAtTheTop(_ page: Page) -> [String] {
    guard let corner = page.corner, page.tab == nil else { return [] }
    let inPage = page.parts.contains { if case .button(corner) = $0 { true } else { false } }
    return inPage || page.others.contains(corner) ? [] : [corner.id]
  }
}
