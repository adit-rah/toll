@preconcurrency import FamilyControls
@preconcurrency import ManagedSettings
import SwiftUI
import TollCore
import TollScreenTime
import TollUI

/// Settings › What stays open at night (D140): what always works, what wasn't chosen, and each
/// block's apps kept open inside its categories, drawn by iOS (`Label(token)`), under the block's
/// name. Nothing here changes anything: the apps are chosen on Blocks.
struct StaysOpenSheet: View {
  let open: StaysOpen
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    SheetPage(height: 610) {
      SheetTitle(Copy.Settings.staysOpen)
      ForEach(open.lines, id: \.self) { line in
        Text(line)
          .tollType(.sheetBody, TollColor.label)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.top, 12)
      }
      ForEach(open.kept) { block in
        SectionHeader(block.name).padding(.horizontal, 4).padding(.top, 20)
        Card {
          let selection = Blocklist.selection(from: block.apps)
          ForEach(Array(selection.applicationTokens), id: \.self) { token in
            Label(token).labelStyle(AppRowLabelStyle())
          }
          ForEach(Array(selection.webDomainTokens), id: \.self) { token in
            Label(token).labelStyle(AppRowLabelStyle(detail: Copy.Blocks.website))
          }
          // Tokens that don't read back (a restore, a demo render) still say how many.
          if Blocklist.isEmpty(selection) {
            Text(Copy.Setup.blockedCount(categories: 0, apps: block.count))
              .tollType(.rowTitle, TollColor.label)
              .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
          }
        }
        .padding(.top, 8)
        Footnote(Copy.Settings.staysOpenKept).padding(.top, TollSpacing.underCard)
      }
    } actions: {
      PrimaryButton(Copy.Setup.done) { dismiss() }
    }
  }
}
