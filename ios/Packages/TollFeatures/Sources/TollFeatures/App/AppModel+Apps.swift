@preconcurrency import FamilyControls
import Foundation
import TollCore
import TollScreenTime

extension AppModel {
  /// Blocks whose apps can't be read back on this phone (`Block.appsLost`, D133): a backup restored
  /// to another iPhone, or an iOS that can't read the old encoding. Only the Screen Time glue can
  /// read a selection, so it's read here and the rule is TollCore's. A selection that reads back
  /// with tokens iOS no longer recognises can't be told apart, and isn't caught.
  var appsLost: Set<BlockID> {
    // Demo blocks hold no real selection; a scenario says when apps are lost.
    #if DEBUG
      if DemoScenario.current != nil { return [] }
    #endif
    return Set(
      state.blocks.filter { block in
        let selection = Blocklist.selection(from: block.apps)
        return block.appsLost(read: Blocklist.items(selection) + selection.categoryTokens.count)
      }
      .map(\.id))
  }
}
