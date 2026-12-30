import Pages
import Promises

/// One thing the stage did, or didn't, for whoever keeps a note of it.
public enum StageMoment: Sendable, Equatable {
  /// A page came up.
  case page(PageID)
  case input(PageInput, on: PageID)
  /// A tap that did nothing: the last one was still being carried out, or the button had only just come.
  case ignored(PageInput, on: PageID)
  /// The arrow or the close in the corner, or a drag from the edge.
  case wayOut
  case tab(Page.Tab)
}
