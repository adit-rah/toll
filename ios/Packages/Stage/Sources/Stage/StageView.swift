#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Words

  #if canImport(UIKit)
    import UIKit
  #endif

  /// Draws the page someone is on, runs its feature and moves between pages.
  public struct StageView<Window: View>: View {
    let host: any StageHost
    let window: (StageBackdrop) -> Window
    let look: (StageBackdrop, CGSize) -> SkyLook?
    /// A page asked for from outside, by a widget or a notification. The stage empties it once the
    /// page is open, so the same one can be asked for again.
    @Binding private var opened: PageID?

    @State var journey: Journey?
    /// What's drawn. It comes after the journey, and is changed by `draw` and `move` alone.
    @State var shown: Shown
    @State var turnedOver = 0
    @State var faded = false
    @State var cover = Cover()
    /// How far the page has gone to the right with the finger, and whether a finger is taking it.
    @State var drag = Drag()
    @State var draggingBack = false
    /// The page the finger came down on, and how many drags there have been.
    @State var draggedFrom = 0
    @State var drags = 0
    /// With Reduce Motion, whether the page before has given way to the one on show.
    @State var turning = Turning()
    /// A page is on its way in.
    @State var arriving = false
    @State var finger = Finger()
    /// Anything someone does, so the 30 seconds start again.
    @State var touches = 0
    /// The light on its way down or up, until it's there. No page begins it: `play` does.
    @State var playing: PictureMoment?
    /// The start of the turn whose sky has the ink of its hour by now.
    @State var inked: ContinuousClock.Instant?
    /// The taps that have no answer yet.
    @State var between = Between()
    /// Counts the pages someone has moved between.
    @State var turn = 0
    /// What the host's revision was when it was last read.
    @State var caughtUp: Int?
    /// Measured from the page on show, so the window can keep its light and land clear of it.
    @State var sky = SkyFrames()
    /// The same from the page a finger uncovers.
    @State var underSky = SkyFrames()
    /// And from the one it dragged off.
    @State var leftSky = SkyFrames()
    /// Where Tonight's words were when it was last on show.
    @State var tonights: (room: Room, words: [CGRect])?
    /// The height the view stands at.
    @State var stand = Stand()
    @State var rearranging = Rearranging()
    @State var felt = Felt()

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var asksForLessMotion
    /// A test says it here, since nothing but the iPhone can set the other.
    var lessMotion: Bool?
    /// A test takes the page with a finger through this: a Mac has none.
    var isDrawn: ((StageView) -> Void)?
    var reduceMotion: Bool { lessMotion ?? asksForLessMotion }
    @Environment(\.accessibilityVoiceOverEnabled) var voiceOver
    @Environment(\.scenePhase) private var scenePhase

    public init(
      features: FeatureList, start: PageID, host: any StageHost,
      opened: Binding<PageID?> = .constant(nil),
      sky: @escaping (StageBackdrop, CGSize) -> SkyLook? = { _, _ in nil },
      @ViewBuilder window: @escaping (StageBackdrop) -> Window
    ) {
      let now = host.snapshot()
      self.host = host
      self.window = window
      look = sky
      _opened = opened
      let journey = Journey(features, at: start, now)
      _journey = State(initialValue: journey)
      let leaving = Leaving(Movement.step.motion(MoveSettings()), back: false)
      _shown = State(initialValue: Shown(journey?.page(now), now, leaving: leaving))
      LookFonts.register()
    }

    var page: Page? { shown.page }
    var now: Snapshot { shown.now }
    var visit: Int { shown.visit }
    var pageID: PageID { journey?.pageID ?? .tonight }
    var light: LightLevel { page.map { .of($0, now) } ?? .evening }
    var isNight: Bool { page.map { LightLevel.isTheirNight($0, now) } ?? false }
    /// Black over a page would leave VoiceOver reading what nobody can see.
    var mayGoBlack: Bool { isNight && !voiceOver }

    public var body: some View {
      GeometryReader { space in
        let room = Room(
          width: space.size.width, height: space.size.height, safeTop: space.safeAreaInsets.top,
          safeBottom: space.safeAreaInsets.bottom, text: TextSize(typeSize))
        if let top = shown.top {
          screen(top, room)
            .safeAreaPadding(.top, room.safeTop - space.safeAreaInsets.top)
        }
      }
      .overlay { if faded { black } }
      .isUnder(cover)
      .sensoryFeedback(trigger: felt) { $1.isRefusal ? .warning : .selection }
      .simultaneousGesture(TapGesture().onEnded { touches += 1 })
      .environment(\.atWork, between.atWork)
      // Every tap can bring a countdown with it, so the clock is set again.
      .task(id: [visit, touches]) { await keepTime() }
      // Only while it's on screen: the wait would otherwise run out in the background, and whoever
      // comes back at night would find black.
      .task(
        id: Alone(
          visit: visit, touches: touches, isOnScreen: scenePhase == .active, voiceOver: voiceOver)
      ) {
        if scenePhase == .active { await waitAlone() }
      }
      .onAppear {
        if isNight { host.dimScreen() }
        isDrawn?(self)
      }
      .onChange(of: isNight) { if isNight { host.dimScreen() } }
      // The morning comes, or VoiceOver is turned on, while it's black.
      .onChange(of: mayGoBlack) { if !mayGoBlack { faded = false } }
      .onChange(of: page.map(Controls.init)) { controlsSlid(from: $0, to: $1) }
      .onChange(of: scenePhase) { if scenePhase == .active { cameBack() } }
      .onChange(of: opened, initial: true) { openAsked() }
      .task(id: host.revision) { await catchUp() }
      .task(id: LightWaits(turns: playing?.turns.count, hasBegun: playing?.hasBegun, visit: visit))
      { await beginPlaying() }
      .task(id: playing) { await finishPlaying() }
      .onChange(of: journey?.pageID, initial: true) { _, page in
        if let page { host.saw(.page(page)) }
      }
      #if canImport(UIKit)
        .onReceive(
          NotificationCenter.default.publisher(for: UIAccessibility.elementFocusedNotification)
        ) { _ in touches += 1 }
      #endif
    }

    private func openAsked() {
      guard let asked = opened else { return }
      opened = nil
      // They've come to see the page.
      faded = false
      touches += 1
      move(MoveCause(fromOutside: true)) { $0.go(asked, now) }
    }

    func context(_ sheet: Sheet, _ room: Room) -> Context {
      let (page, now) = (sheet.page, sheet.now)
      return Context(
        light: .of(page, now),
        palette: LightLevel.of(page, now).palette(page, skyLook(sheet, room)),
        layout: page.layout, text: room.text, width: room.between,
        screen: room.screen, now: now, stepsTimes: page.stepsTimes, slides: settings.slides,
        send: { [drawn = page.id] in send($0, from: drawn) },
        follow: { follow($0) },
        scrolledTo: sheet.scrolled ?? journey?.scrolled ?? 0,
        scrolled: { [drawn = page.id] in
          touches += 1
          if drawn == pageID { journey?.scrolled = $0 }
        },
        turnedOver: turnedOver,
        window: { picture, moves, words, buttons in
          let backdrop = StageBackdrop(
            picture: picture, snapshot: now, moves: moves, thumbnail: true, words: words,
            buttons: buttons)
          return AnyView(window(backdrop))
        },
        widget: {
          AnyView(window(StageBackdrop(picture: nil, snapshot: now, thumbnail: true, widget: $0)))
        })
    }

    private func screen(_ top: Sheet, _ room: Room) -> some View {
      let seen = shown.seen ?? top
      let (context, sheets) = (context(seen, room), shown.sheets)
      return ZStack(alignment: .bottom) {
        ZStack {
          ForEach(sheets, id: \.visit) { words($0, room) }
          holding(top, room)
        }
        .allowsHitTesting(!shown.waits)
        .leaves(
          BackDrag.leads(from: top.page),
          began: { beginDragBack(width: room.width) }, moved: dragBack,
          ended: { endDragBack($0, width: room.width) }, scrubbed: takeWayOut)
        if let sheet = sheets.last(where: { $0.page.tab != nil }), let tab = sheet.page.tab {
          let stays = sheets.allSatisfy { $0.page.tab != nil }
          // Its light goes over to the tab at once, and its colors with the page.
          let colors = stays ? seen : sheet
          TabBar(
            current: tab, palette: self.context(colors, room).palette, slides: context.turns,
            hourTurns: hourTurns(colors, room),
            show: show
          )
          .frame(height: Metrics.Tabs.height)
          .padding(.horizontal, room.underTabs)
          // From the bottom of the screen, whatever covers it: the keyboard comes over it.
          .padding(.bottom, room.underTabs - room.safeBottom)
          // It belongs to the page that has it, and goes and comes with that.
          .modifier(
            FollowsFinger(
              drag: stays ? nil : drag, isBeside: sheet.isBeside, width: room.width)
          )
          .modifier(InTurn(turning: turning, sheet: stays ? nil : sheet))
          .allowsHitTesting(stays || isSeen(sheet))
          .accessibilityHidden(!stays && !isSeen(sheet))
          .transition(sheet.isOnShow ? shown.leaving.words : .still)
          // What goes is drawn under what stays, unless it's told otherwise: a long page's foot hid it.
          .zIndex(1)
        }
      }
      .watchesFinger { cameDown($0, at: $1) }
      .background(alignment: .top) {
        ZStack(alignment: .top) { ForEach(sheets, id: \.pictures) { behind($0, room) } }
          // Between a page that has gone and the one that comes there's its ground, and no hole. It isn't
          // among the pictures: they lie by their number there, and all but the first lay under it.
          .background {
            context.palette.ground.color.animation(goesOver, value: context.palette.ground)
          }
          .ignoresSafeArea()
      }
      .onChange(of: shown.asked) { leaveOff(in: room) }
      .task(id: Drawn(visit: shown.waits ? visit : nil, sky: sky)) { await passOnceDrawn(in: room) }
      .onChange(of: Stand.Place(land: land(top, room), visit: visit), initial: true) {
        viewMoves(to: $1.land)
      }
      .task(id: inkComes(top, room)) { await waitForInk(inkComes(top, room)) }
      .preferredColorScheme(darkWords(seen, room) ? .light : .dark)
      #if os(iOS)
        // Awake at night the clock at the top would be the brightest thing, and would say the time.
        .statusBarHidden(context.light == .awake)
      #endif
    }

    private func isSeen(_ sheet: Sheet) -> Bool { sheet.visit == shown.seen?.visit }

    /// The words and buttons of a page.
    private func words(_ sheet: Sheet, _ room: Room) -> some View {
      let context = context(sheet, room)
      return PageView(
        page: sheet.page, room: room, context: context,
        leave: { if !draggingBack { takeWayOut() } }, onSky: onSky(sheet, room, context),
        showsSkyWords: showsSkyWords(sheet, room),
        frames: Binding(
          get: { measured(sheet) },
          // A page on its way out is measured too, and says nothing about the one that came.
          set: { [visit = sheet.visit, home = sheet.page.id == .tonight] new in
            if visit == self.visit {
              follow { sky = new }
              if home, !new.words.isEmpty { tonights = (room, new.words) }
            } else if visit == shown.under?.visit {
              underSky = new
            }
          })
      )
      .modifier(FollowsFinger(drag: drag, isBeside: sheet.isBeside, width: room.width))
      .modifier(InTurn(turning: turning, sheet: sheet))
      .allowsHitTesting(sheet.isOnShow)
      // VoiceOver finds the page that's seen: never both, and never none.
      .accessibilityHidden(!isSeen(sheet))
      .transition(sheet.isOnShow ? shown.leaving.words : .still)
    }

    /// The clear sky between the words and what hangs under it: held, it opens Windows.
    @ViewBuilder private func holding(_ sheet: Sheet, _ room: Room) -> some View {
      let top = sky.wordsEnd ?? room.safeTop
      let bottom = hasView(sheet, room) ? sky.landBegins.map(room.tonight) ?? 0 : 0
      if let windows = WindowLife.held(sheet.page, now), bottom - top >= Metrics.tap {
        let open = {
          felt.feel(atNight: light.isNight)
          move(MoveCause(tab: journey?.tab)) { $0.go(windows, now) }
        }
        Color.clear
          .contentShape(Rectangle())
          // No more than that: a fixed height makes the page as tall as the screen, and the tab bar
          // is pushed off it.
          .frame(maxHeight: bottom - top)
          // iPhone's own hold: it answers at half a second, and lets go of a finger that strays.
          .onLongPressGesture(perform: open)
          // It's a short way there. VoiceOver has the row in Settings, and nothing to find in a sky.
          .accessibilityHidden(true)
          .padding(.top, max(0, top - room.safeTop))
          .frame(maxHeight: .infinity, alignment: .top)
      }
    }

    private var black: some View {
      BlackOver {
        faded = false
        touches += 1
      }
    }
  }
#endif
