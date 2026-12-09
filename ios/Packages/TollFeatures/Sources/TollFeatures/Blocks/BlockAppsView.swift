@preconcurrency import FamilyControls
@preconcurrency import ManagedSettings
import SwiftUI
import TollCore
import TollScreenTime
import TollUI

/// Block · apps picked: iOS's own rows, the counts against the limit, and Done (off over it).
struct BlockAppsView: View {
  @Bindable var model: BlockEditorModel
  @Environment(\.dismiss) private var dismiss
  @State private var picking = false

  var body: some View {
    let limits = model.limits()
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ScreenTitle(Copy.Blocks.apps, kind: .pushed)
        Card {
          ForEach(Array(model.selection.categoryTokens), id: \.self) { token in
            Label(token).labelStyle(AppRowLabelStyle(detail: Copy.Blocks.wholeCategory))
          }
          ForEach(Array(model.selection.applicationTokens), id: \.self) { token in
            Label(token).labelStyle(AppRowLabelStyle())
          }
          ForEach(Array(model.selection.webDomainTokens), id: \.self) { token in
            Label(token).labelStyle(AppRowLabelStyle(detail: Copy.Blocks.website))
          }
          ChooseMoreRow(
            Blocklist.isEmpty(model.selection) ? Copy.Setup.chooseApps : Copy.Setup.chooseMore
          ) { picking = true }
        }
        .padding(.top, 20)
        // One under the other at accessibility sizes, so neither breaks a word per line (D139).
        ViewThatFits(in: .horizontal) {
          HStack {
            thisBlock.fixedSize()
            Spacer(minLength: 8)
            allBlocks(limits).fixedSize()
          }
          VStack(alignment: .leading, spacing: 4) {
            thisBlock.fixedSize(horizontal: false, vertical: true)
            allBlocks(limits).fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 4)
        .padding(.top, TollSpacing.underCard)
        CapacityBar(used: limits.appsUsed, of: limits.appsMax)
          .padding(.horizontal, 4)
          .padding(.top, 8)
        if limits.appsOver > 0 {
          NoteCard(
            Copy.Blocks.overLimit(limits.appsMax, remove: limits.appsOver),
            severity: .broken
          )
          .padding(.top, 12)
        }
        // The night's apps, as in setup: a whole category can catch one needed at night (D133).
        if model.isSleep {
          Footnote(Copy.Blocks.nightAppsNote).padding(.top, TollSpacing.underCard)
        }
        // Beside it, any block's way to keep one app of a category open (D140).
        if model.hasCategories {
          Footnote(Copy.Blocks.keptOpenHint).padding(.top, 8)
          KeptOpenSection(model: model).padding(.top, 24)
        }
      }
      .tollGutter()
      .padding(.bottom, 24)
    }
    .background(TollColor.bg)
    .animation(Motion.stateChange, value: limits.appsOver)
    .animation(Motion.stateChange, value: model.keptOpenOver)
    .tollBottomBar {
      PrimaryButton(Copy.Setup.done) { dismiss() }
        .disabled(
          limits.appsOver > 0 || model.keptOpenOver || Blocklist.isEmpty(model.selection))
    }
    .tollPushed(Copy.Blocks.apps)
    .toolbar(.hidden, for: .tabBar)
    .familyActivityPicker(isPresented: $picking, selection: $model.selection)
  }

  private var thisBlock: some View {
    Text(Copy.Blocks.thisBlock(Blocklist.items(model.selection)))
      .tollType(.detail, TollColor.label2)
  }

  private func allBlocks(_ limits: BlockLimits) -> some View {
    Text(Copy.Blocks.allBlocks(limits.appsUsed, of: limits.appsMax))
      .tollType(
        limits.appsOver > 0 ? .trailing : .detail,
        limits.appsOver > 0 ? TollColor.warn : TollColor.label2)
  }
}

/// Always open (D140): the apps a block keeps open inside its categories, iOS's own rows, their
/// count against the block's limit, and a second picker to choose them, its own sheet.
private struct KeptOpenSection: View {
  @Bindable var model: BlockEditorModel
  @State private var picking = false

  var body: some View {
    let max = model.app.config.blocks.maxKeptOpen
    VStack(alignment: .leading, spacing: 0) {
      SectionHeader(Copy.Blocks.keptOpenTitle).padding(.horizontal, 4)
      Card {
        ForEach(Array(model.keptOpen.applicationTokens), id: \.self) { token in
          Label(token).labelStyle(AppRowLabelStyle())
        }
        ForEach(Array(model.keptOpen.webDomainTokens), id: \.self) { token in
          Label(token).labelStyle(AppRowLabelStyle(detail: Copy.Blocks.website))
        }
        // Saved apps that don't read back here (a demo render) still say how many.
        if Blocklist.isEmpty(model.keptOpen) && model.keptOpenCount > 0 {
          Text(Copy.Setup.blockedCount(categories: 0, apps: model.keptOpenCount))
            .tollType(.rowTitle, TollColor.label)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
        }
        ChooseMoreRow(
          model.keptOpenCount == 0 ? Copy.Blocks.chooseKeptOpen : Copy.Setup.chooseMore
        ) { picking = true }
      }
      .padding(.top, 8)
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(Copy.Blocks.keptOpenNote)
          .tollType(.detail, TollColor.label2)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        Text(Copy.Blocks.keptOpenUsed(model.keptOpenCount, of: max))
          .tollType(
            model.keptOpenOver ? .trailing : .detail,
            model.keptOpenOver ? TollColor.warn : TollColor.label2
          )
          .fixedSize()
      }
      .padding(.horizontal, 4)
      .padding(.top, TollSpacing.underCard)
      if model.keptOpenOver {
        NoteCard(Copy.Blocks.keptOpenOver(max), severity: .broken).padding(.top, 12)
      }
    }
    .familyActivityPicker(
      headerText: Copy.Blocks.keptOpenNote, isPresented: $picking, selection: $model.keptOpen)
  }
}
