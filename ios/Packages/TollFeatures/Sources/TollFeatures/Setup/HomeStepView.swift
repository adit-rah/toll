import SwiftUI
import TollCore
import TollUI

/// Setup's home step (D153): "Is this home?" with where the phone is already on the map, one tap
/// to keep it, and "Not home right now" or "Skip". iOS's While Using prompt comes as the step
/// opens, under its title and its one line, the one thing kept; the prompt's purpose string says
/// what location is for. It's asked nowhere else in setup, and Always is asked once home is set.
/// Nothing is kept before Ready's Done.
struct HomeStepView: View {
  let model: SetupModel
  @Environment(\.dynamicTypeSize) private var typeSize

  private var home: SetHomeModel { model.homeModel }

  var body: some View {
    SetupPage(
      title: Copy.Setup.homeStepTitle, subtitle: Copy.Setup.homeStepLine, endsWithLink: true
    ) {
      if home.mapBlocked {
        // Location is off: the note's glyph says it, where the map would have placed home (#76).
        NoteCard(Copy.Setup.homeStepOff, severity: .degraded).padding(.top, 24)
      } else {
        HomeMap(model: home, height: 240).padding(.top, 24)
        HomeRow(model: home).padding(.top, 16)
        HomeSizes(model: home).padding(.top, 12)
        // Under the sizes, so finding a fix, or not, moves nothing above it.
        if home.locating { Footnote(Copy.Setup.finding).padding(.top, 14) }
        if home.noFix { Footnote(Copy.Setup.noFix).padding(.top, 14) }
      }
      // At accessibility sizes the two links don't share a line: Skip scrolls with the page and
      // Not home right now keeps the link's place under the button, as on the purchase sheet (D133).
      if typeSize.isAccessibilitySize, !home.mapBlocked {
        skip.padding(.top, 16)
      }
    } actions: {
      if home.mapBlocked {
        // Short of While Using and Precise, nothing can be placed: setup goes on without home.
        PrimaryButton(Copy.Setup.continue) { model.notHomeNow() }
        LinkRoom(type: .smallQuiet)
      } else {
        if home.noFix {
          PrimaryButton(Copy.Setup.tryAgain) { Task { await home.retryLocate() } }
        } else {
          PrimaryButton(Copy.Setup.yesThisIsHome) { model.homeHere() }
            .disabled(home.home == nil)
        }
        HStack(spacing: 0) {
          if !typeSize.isAccessibilitySize { skip }
          QuietButton(Copy.Setup.notHomeNow, type: .smallQuiet) { model.notHomeNow() }
            .frame(maxWidth: .infinity)
        }
      }
    }
    // The step is the place location is for, so its prompt comes with it (D153); demos never ask.
    .task {
      if home.asksFirst, home.placesHome { home.askLocation() }
      await home.locate()
    }
    .onChange(of: model.app.location) { Task { await home.locate() } }
  }

  private var skip: some View {
    QuietButton(Copy.Setup.skip, type: .smallQuiet) { model.skipHome() }
      .frame(maxWidth: .infinity)
  }
}
