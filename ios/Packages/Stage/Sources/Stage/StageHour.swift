#if canImport(SwiftUI)
  import Look
  import Pages
  import StageRules
  import SwiftUI

  /// The hour turning with the light: the words over the sky, the clock at the top and the bar of tabs go
  /// by what the window says, and so by the sky as it is.
  extension StageView {
    /// When the words over a page's sky take the ink of the hour it goes to.
    struct InkComes: Equatable {
      let began: ContinuousClock.Instant
      let after: Double
    }

    func inkComes(_ sheet: Sheet, _ room: Room) -> InkComes? {
      guard hasView(sheet, room), let began = light(on: sheet)?.turns.last?.began,
        let turn = skyLook(sheet, room)?.turn
      else { return nil }
      return InkComes(began: began, after: turn.reads)
    }

    func waitForInk(_ comes: InkComes?) async {
      guard let comes else { return }
      try? await Task.sleep(
        until: comes.began.advanced(by: .seconds(comes.after)), clock: .continuous)
      if !Task.isCancelled { inked = comes.began }
    }

    private func hasTurned(_ sheet: Sheet) -> Bool {
      guard let playing = light(on: sheet) else { return true }
      return playing.hasBegun && inked == playing.turns.last?.began
    }

    /// Dark words on a day sky and on paper need a dark status bar, whatever the phone is set to.
    func darkWords(_ sheet: Sheet, _ room: Room) -> Bool {
      let light = LightLevel.of(sheet.page, sheet.now)
      // With no view the words are on the page's own color, which only paper makes pale.
      guard hasView(sheet, room) else { return light == .paper }
      return skyLook(sheet, room).map { $0.ink(turned: hasTurned(sheet)) == .dark }
        ?? (light == .day)
    }

    /// Words on the sky take the ink the window asks for.
    func onSky(_ sheet: Sheet, _ room: Room, _ context: Context) -> Color {
      guard hasView(sheet, room) else { return context.ink }
      return switch skyLook(sheet, room)?.wordsInk(turned: hasTurned(sheet)) {
      case .light: Colors.text.color
      case .dark: Colors.textOnDaySky.color
      case .locked: Hour.locked.text.color
      case nil: context.light == .day ? Colors.textOnDaySky.color : context.ink
      }
    }

    func showsSkyWords(_ sheet: Sheet, _ room: Room) -> Bool {
      guard hasView(sheet, room) else { return true }
      return skyLook(sheet, room)?.showsWords(turned: hasTurned(sheet)) ?? true
    }

    /// How a color of the page's own gets to the next hour. Nil is at once, where no light moves.
    /// With Reduce Motion it's while the old page goes.
    func hourTurns(_ sheet: Sheet, _ room: Room) -> Animation? {
      if let goesOver { return goesOver }
      guard hasView(sheet, room), let turn = skyLook(sheet, room)?.turn else { return nil }
      return .easeInOut(duration: turn.ends - turn.begins)
        .delay(StageNumbers.lightWaits + turn.begins)
    }
  }

  extension View {
    /// Words on the sky come once they read there.
    func comesWithTheSky(_ shows: Bool) -> some View {
      animation(.easeOut(duration: StageNumbers.wordsComeIn)) {
        $0.opacity(shows ? 1 : StageNumbers.unseen)
      }
    }
  }
#endif
