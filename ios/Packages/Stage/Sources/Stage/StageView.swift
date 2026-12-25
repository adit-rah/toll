#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI
  import Words

  /// Draws the page someone is on, runs its feature and moves between pages.
  public struct StageView<Window: View>: View {
    private let host: any StageHost
    private let window: (StageBackdrop) -> Window
    private let ink: (StageBackdrop, CGSize) -> SkyInk?
    /// A page asked for from outside, by a widget or a notification.
    private let opened: PageID?

    @State private var journey: Journey?
    @State private var now: Snapshot
    @State private var motion = Movement.step.motion(MoveSettings())
    @State private var visit = 0
    @State private var goingBack = false
    @State private var faded = false
    @State private var pulled = 0.0
    @State private var deaf = false
    @State private var touches = 0
    @State private var locks = 0
    /// Measured from the page on show, so the window can keep its light and land clear of it.
    @State private var sky = SkyFrames()

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    public init(
      features: FeatureList, start: PageID, host: any StageHost, opened: PageID? = nil,
      ink: @escaping (StageBackdrop, CGSize) -> SkyInk? = { _, _ in nil },
      @ViewBuilder window: @escaping (StageBackdrop) -> Window
    ) {
      let now = host.snapshot()
      self.host = host
      self.window = window
      self.ink = ink
      self.opened = opened
      _now = State(initialValue: now)
      _journey = State(initialValue: Journey(features, at: start, now))
      LookFonts.register()
    }

    private var page: Page? { journey?.page(now) }
    private var light: LightLevel { page.map { .of($0, now) } ?? .lists }

    public var body: some View {
      GeometryReader { space in
        let room = Room(
          width: space.size.width, height: space.size.height, safeTop: space.safeAreaInsets.top,
          safeBottom: space.safeAreaInsets.bottom, text: TextSize(typeSize))
        if let page {
          screen(page, room)
        }
      }
      .overlay { if faded { black } }
      .simultaneousGesture(TapGesture().onEnded { touches += 1 })
      .simultaneousGesture(drag, including: dragID == nil ? .subviews : .all)
      .environment(\.pastTheLine, LockDrag(pulled).pastTheLine)
      .sensoryFeedback(.impact(flexibility: .soft), trigger: locks)
      .task(id: visit) { await keepTime() }
      .task(id: [visit, touches]) { await waitAlone() }
      .onAppear { if light.isNight { host.dimScreen() } }
      .onChange(of: light.isNight) { if light.isNight { host.dimScreen() } }
      .onChange(of: opened) {
        if let opened { move(MoveCause(fromOutside: true)) { $0.go(opened, now) } }
      }
    }

    /// Dark words on a day sky and on paper need a dark status bar, whatever the phone is set to.
    private func darkWords(_ page: Page, _ room: Room) -> Bool {
      // With no picture the words are on the page's own color, which only paper makes pale.
      guard room.pictureHeight(page) > 0 else { return light == .paper }
      if let ink = skyInk(page, room) { return ink == .dark }
      return light == .day
    }

    private func context(_ page: Page, _ room: Room) -> Context {
      Context(
        light: .of(page, now), text: room.text, width: room.between, now: now,
        send: { send($0) },
        window: { picture, moves in
          AnyView(
            window(StageBackdrop(picture: picture, snapshot: now, moves: moves, thumbnail: true)))
        })
    }

    private func screen(_ page: Page, _ room: Room) -> some View {
      let context = context(page, room)
      return VStack(spacing: 0) {
        ZStack {
          PageView(
            page: page, room: room, context: context, leave: leave, deaf: deaf,
            ink: skyInk(page, room), frames: $sky
          )
          .id(visit)
          .transition(motion.transition(back: goingBack))
        }
        .clipped()
        if let tab = page.tab {
          TabBar(current: tab, ink: context.ink, show: show)
            .padding(.bottom, room.safeBottom > 0 ? -12 : 4)
        }
      }
      .padding(.bottom, page.tab == nil ? Fit.bottomPadding(safeBottom: room.safeBottom) : 0)
      .background(alignment: .top) { behind(page, room, context).ignoresSafeArea() }
      .preferredColorScheme(darkWords(page, room) ? .light : .dark)
    }

    /// What the window behind this page is asked to draw.
    private func backdrop(_ page: Page) -> StageBackdrop {
      let onSky = page.layout == .home || page.layout == .whole
      let top = page.layout == .home ? sky.anchoredTop : nil
      return StageBackdrop(
        picture: page.picture, snapshot: now, pulled: pulled, moves: page.layout == .home,
        words: onSky ? [sky.words].compactMap { $0 } : [],
        horizon: top.map { $0 - StageNumbers.landAboveList })
    }

    private func skyInk(_ page: Page, _ room: Room) -> SkyInk? {
      let height = room.pictureHeight(page)
      guard height > 0 else { return nil }
      return ink(backdrop(page), CGSize(width: room.width, height: height))
    }

    /// The page's color, and the picture where the layout has one. It isn't replaced between pages,
    /// so it stays in sight the whole way.
    private func behind(_ page: Page, _ room: Room, _ context: Context) -> some View {
      let height = room.pictureHeight(page)
      let land = context.palette.page?.color ?? NearLand.color(context.light)
      return ZStack(alignment: .top) {
        land
        if height > 0 {
          window(backdrop(page))
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay(alignment: .bottom) {
              if page.layout == .above {
                LinearGradient(
                  colors: [land.opacity(0), land], startPoint: .top, endPoint: .bottom
                )
                .frame(height: Metrics.Page.pictureFade)
              }
            }
            .clipped()
        }
        if page.layout == .home, height > 0, let words = sky.words, let top = sky.anchoredTop,
          Fit.listNeedsGround(wordsEnd: words.maxY, listTop: top)
        {
          ListGround(color: NearLand.color(context.light), listTop: top)
        }
      }
      .animation(motion.shape == .tilt ? motion.animation : nil, value: height)
    }

    private var black: some View {
      let words = StageWords().tapToBringBack
      return Button {
        faded = false
        touches += 1
      } label: {
        ZStack(alignment: .bottom) {
          Colors.awakePage.color.ignoresSafeArea()
          Say(words, .small)
            .foregroundStyle(Colors.awakeOutline.color)
            .padding(.bottom, 40)
        }
      }
      .buttonStyle(.plain)
      .transition(.opacity)
      .accessibilityLabel(words.voice)
    }

    // MARK: - What a tap does

    private var dragID: String? {
      for case .dragToLock(let id, _, _) in page?.parts ?? [] { return id }
      return nil
    }

    private var drag: some Gesture {
      DragGesture(minimumDistance: 8)
        .onChanged { pulled = LockDrag($0.translation.height).points }
        .onEnded { value in
          if LockDrag(value.translation.height).locks, let id = dragID { send(.tap(id)) }
          withAnimation(.smooth(duration: StageNumbers.fade)) { pulled = 0 }
        }
    }

    private func send(_ input: PageInput) {
      guard let steps = journey?.tap(input, now) else { return }
      Task {
        for step in steps { await run(step) }
        refresh()
      }
    }

    private func run(_ step: PageStep) async {
      switch step {
      case .go(let page):
        refresh()
        move(MoveCause(tab: journey?.tab)) { $0.go(page, now) }
      case .back: leave()
      case .close: move(MoveCause(tab: journey?.tab), back: true) { $0.close() }
      case .fade: withAnimation(.easeInOut(duration: StageNumbers.fade)) { faded = true }
      case .send, .ask, .call, .text, .openLink, .share:
        if let answer = await host.carryOut(step) { send(answer) }
      }
    }

    private func leave() {
      move(MoveCause(tab: journey?.tab), back: true) {
        if page?.wayOut == .close { $0.close() } else { $0.back() }
      }
    }

    private func show(_ tab: Page.Tab) {
      move(MoveCause()) { $0.show(tab, now) }
    }

    /// Picks the movement from the two pages and why, then makes the change.
    private func move(
      _ cause: MoveCause, back: Bool = false, to fresh: Snapshot? = nil,
      _ change: (inout Journey) -> Void
    ) {
      guard let before = page, var next = journey else { return }
      change(&next)
      let moment = fresh ?? now
      guard let after = next.page(moment) else { return }
      let changed = before.id != after.id || fresh != nil
      let settings = MoveSettings(
        reduceMotion: reduceMotion, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
        afterLock: moment.lock.isNight)
      motion = Movement.between(before, after, cause).motion(settings)
      goingBack = back
      // A button that has just arrived must not take the tap meant for the one before it.
      deaf = changed && before.main?.id != after.main?.id
      // The page on its way out has to hear how it leaves before it goes.
      Task {
        withAnimation(motion.animation) {
          journey = next
          now = moment
          if changed { visit += 1 }
        }
        if deaf {
          try? await Task.sleep(for: .seconds(StageNumbers.deafOnArrival))
          deaf = false
        }
      }
    }

    // MARK: - Time

    private func refresh() {
      let fresh = host.snapshot()
      let lockHappened = !now.lock.isLocked && !now.lock.isNight && fresh.lock.isLocked
      let morning = now.lock.isNight && !fresh.lock.isNight
      if lockHappened { locks += 1 }
      if lockHappened || morning {
        let cause = MoveCause(lockHappened: lockHappened, firstLookThisMorning: morning)
        move(cause, to: fresh) { _ in }
      } else {
        now = fresh
      }
    }

    private func keepTime() async {
      let counting = (page?.parts ?? []).contains {
        switch $0 {
        case .countdown, .undo: true
        default: false
        }
      }
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(counting ? 1 : 20))
        if !Task.isCancelled { refresh() }
      }
    }

    /// Left alone, a page is told. After the lock it also fades to black, and nothing changes.
    private func waitAlone() async {
      try? await Task.sleep(for: .seconds(Metrics.HalfAsleep.fadeAfterSeconds))
      if Task.isCancelled { return }
      send(.leftAlone)
      // Black over a page would leave VoiceOver reading what nobody can see.
      if light.isNight, !voiceOver {
        withAnimation(.easeInOut(duration: StageNumbers.fade)) { faded = true }
      }
    }
  }
#endif
