#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// What's behind the words of a page: its color, and its view or its air.
  extension StageView {
    /// Where the page put its words.
    func measured(_ sheet: Sheet) -> SkyFrames {
      switch sheet.place {
      case .onShow, .coming: sky
      case .under: underSky
      case .left: leftSky
      }
    }

    /// Where the land of its view meets the sky, once it has been measured. Nil where it has none. The
    /// window says so: its land is further over the words on one page than on another.
    func land(_ sheet: Sheet, _ room: Room) -> Double? {
      guard hasView(sheet, room), let begins = measured(sheet).landBegins else { return nil }
      return skyLook(sheet, room)?.horizon ?? begins
    }

    /// Between two pages that show it the view slides, and takes the one that goes along. With Reduce
    /// Motion both are there at once.
    func viewMoves(to land: Double?) {
      withAnimation(viewGoes(to: land)) { stand.land = land }
      stand.stood = land
    }

    private func viewGoes(to land: Double?) -> Animation? {
      guard shown.viewGoesOn, !reduceMotion, let old = stand.stood, let land else { return nil }
      return shown.leaving.view(from: old, to: land)
    }

    func hasView(_ sheet: Sheet, _ room: Room) -> Bool {
      room.hasView(
        sheet.page, words: measured(sheet).wordsEnd, land: measured(sheet).landBegins)
    }

    /// Dark words on a day sky and on paper need a dark status bar, whatever the phone is set to.
    func darkWords(_ sheet: Sheet, _ room: Room) -> Bool {
      // With no view the words are on the page's own color, which only paper makes pale.
      guard hasView(sheet, room) else { return light == .paper }
      return skyLook(sheet, room).map { $0.ink == .dark } ?? (light == .day)
    }

    /// Words on the sky take the ink the window asks for.
    func onSky(_ sheet: Sheet, _ room: Room, _ context: Context) -> Color {
      guard hasView(sheet, room) else { return context.ink }
      return switch skyLook(sheet, room)?.ink {
      case .light: Colors.text.color
      case .dark: Colors.textOnDaySky.color
      case .locked: Hour.locked.text.color
      case nil: context.light == .day ? Colors.textOnDaySky.color : context.ink
      }
    }

    /// What the window behind this page is asked to draw.
    func backdrop(_ sheet: Sheet, _ room: Room, goesOn: Animation? = nil) -> StageBackdrop {
      let (page, now, sky) = (sheet.page, sheet.now, measured(sheet))
      let night = LightLevel.of(page, now).isNight
      let isHome = page.layout == .home
      let land = isHome ? room.tonight(sky.landBegins) : sky.landBegins ?? room.screen
      return StageBackdrop(
        picture: page.layout == .list
          ? nil : NightPicture.shown(page.picture, night: night), snapshot: now,
        moves: WindowLife.moves(page) && !night, words: sky.words,
        home: page.id == .tonight, arriving: playing,
        landBegins: land, holdsStill: isHome,
        goesOn: goesOn, skyLight: page.skyLight, evening: page.evening,
        afterLock: night)
    }

    /// The hour and the land as the window has them. A page for reading takes its colors from it too, so
    /// it gets later with the evening as the view does.
    func skyLook(_ sheet: Sheet, _ room: Room) -> SkyLook? {
      guard sheet.page.light != .paper else { return nil }
      return look(backdrop(sheet, room), CGSize(width: room.width, height: room.screen))
    }

    /// The page's color, and its view or its air. While it shows the same it isn't replaced, so it stays
    /// in sight the whole way. Another one is there at once and the old one fades off it (`Shown`):
    /// nothing slides, and no part of it is seen arriving after the rest.
    func behind(_ sheet: Sheet, _ room: Room) -> some View {
      let context = context(sheet, room)
      let land = context.palette.ground.color
      return ZStack(alignment: .top) {
        land
        if hasView(sheet, room) {
          let stands = self.land(sheet, room)
          let backdrop = backdrop(
            sheet, room, goesOn: sheet.isOnShow ? viewGoes(to: stands) : nil)
          ZStack(alignment: .top) {
            window(backdrop).frame(width: room.width, height: room.screen)
              .modifier(
                StandsWithTheOthers(
                  stand: sheet.isOnShow ? stand : nil, land: stands ?? 0))
            if NightPicture.isShaded(sheet.page.picture, night: context.night) {
              land.opacity(StageNumbers.nightShade)
            }
          }
          // Among large words it goes with them.
          .offset(y: -measured(sheet).scrolled)
        } else {
          Air(color: context.palette.air.color, ground: land)
        }
      }
      // It fades as one, and not its color through its view.
      .compositingGroup()
      .modifier(FollowsFinger(drag: drag, isBeside: sheet.isBeside, width: room.width))
      .transition(sheet.isOnShow ? shown.leaving.picture : .still)
      .zIndex(-Double(sheet.pictures))
    }
  }
#endif
