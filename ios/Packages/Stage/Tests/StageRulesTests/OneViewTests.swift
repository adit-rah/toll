import Pages
import Promises
import Testing

@testable import StageRules

/// Between two pages that show the view there's one view, and it moves. Two were seen over each other,
/// each at the height of its own page.
@Suite struct OneViewTests {
  private static let kinds: [Page.Layout] = [.home, .view]
  private static let evening = moment(21)
  private static let night = moment(23, 30, state: nightState)

  private static func page(
    _ id: String, _ layout: Page.Layout, light: Page.SkyLight = .byTheClock, hour: Int? = nil,
    evening: Double? = nil
  ) -> Page {
    Page(
      PageID(id), layout, title: word(id),
      picture: hour.map { .window(moment(12).window, at: TimeOfDay($0)) }, skyLight: light,
      evening: evening)
  }

  private func turned(
    _ from: Page, _ to: Page, _ now: Snapshot, _ later: Snapshot, by movement: Movement = .tilt,
    moving: Bool = false, asOne: Bool = false, down: Bool = false
  ) -> Shown {
    let settings = MoveSettings(reduceMotion: asOne, afterLock: later.lock.isNight)
    var shown = Shown(from, now, leaving: Leaving(Movement.step.motion(settings), back: false))
    shown.turn(
      to: to, later, leaving: Leaving(movement.motion(settings), back: false, asOne: asOne))
    _ = shown.arrive(moving: moving, down: down)
    return shown
  }

  /// There, back, as the light moves, and once it's still: the lock, its undoing and the morning.
  @Test(arguments: kinds, kinds)
  func everyPairHasOne(from: Page.Layout, to: Page.Layout) {
    let (one, two) = (Self.page("one", from), Self.page("two", to))
    let (evening, night) = (Self.evening, Self.night)
    #expect(night.lock.isNight && !evening.lock.isNight)
    for (now, later) in [(evening, night), (night, evening), (evening, evening), (night, night)] {
      for movement in Movement.allCases {
        let shown = turned(one, two, now, later, by: movement, moving: true)
        #expect(shown.pictures == 0 && shown.viewGoesOn && shown.visit == 1)
      }
    }
    for now in [evening, night] {
      let shown = turned(one, two, now, now)
      #expect(shown.pictures == 0 && shown.viewGoesOn)
    }
  }

  /// With Reduce Motion the view was at the next page's height at once, behind words that were still
  /// there, and the moon was seen with the light. A page goes as one, and then the next one comes as one.
  @Test func withReduceMotionOnePageIsGoneBeforeTheNextComes() {
    let settings = MoveSettings(reduceMotion: true)
    for movement in Movement.allCases where movement != .iPhonesOwn {
      for back in [false, true] {
        for (toView, brings) in [(true, true), (true, false), (false, false)] {
          let leaving = Leaving(
            movement.motion(settings), back: back, toView: toView, bringsView: brings, asOne: true)
          #expect(leaving.pictureGoes == (0, leaving.motion.wordsLeave))
          #expect(leaving.pictureComes == (leaving.motion.wordsLeave, leaving.motion.seconds))
          #expect(leaving.wordsCome == leaving.pictureComes)
        }
      }
    }
    let layouts: [Page.Layout] = [.home, .view, .list]
    for (now, later) in [
      (Self.evening, Self.evening), (Self.evening, Self.night), (Self.night, Self.evening),
      (Self.night, Self.night),
    ] {
      for from in layouts {
        for to in layouts {
          let shown = turned(Self.page("one", from), Self.page("two", to), now, later, asOne: true)
          #expect(!shown.viewGoesOn)
          // Two pages for reading have no view to take along, only the one ground.
          #expect(shown.pictures == (from == .list && to == .list ? 0 : 1))
        }
      }
    }
  }

  /// The town of the one page was seen beside the town of the other, for a light that only one has.
  @Test(arguments: kinds, kinds)
  func aLightComesAndGoesOverOneLand(from: Page.Layout, to: Page.Layout) {
    let without = Self.page("two", to, light: .absent, evening: 1)
    for (one, two) in [(Self.page("one", from), without), (without, Self.page("one", from))] {
      let shown = turned(one, two, Self.evening, Self.evening)
      #expect(shown.pictures == 0 && shown.viewGoesOn)
    }
  }

  /// The time came while roofs still stood in its place.
  @Test func tonightsWordsWaitForTheViewToGoDown() {
    let (view, home) = (Self.page("one", .view), Self.page("two", .home))
    let down = turned(view, home, Self.evening, Self.evening, down: true).leaving
    let moves = down.viewMoves(from: 200, to: 400)
    #expect(down.wordsCome.from > moves.from && down.wordsCome.to == moves.to)
    #expect(down.wordsCome.to < 0.35)
    // Up, or to words that stand on the land, there's nothing to wait for.
    for (one, two, down) in [(view, home, false), (home, view, true), (view, view, true)] {
      let leaving = turned(one, two, Self.evening, Self.evening, down: down).leaving
      #expect(leaving.wordsCome == (leaving.motion.wordsLeave, leaving.motion.seconds))
    }
  }

  /// Another hour with another light can't be the same picture. It fades, and the one
  /// that goes is taken along to the height of the one that comes.
  @Test(arguments: kinds, kinds)
  func whatLooksAnotherFadesAtTheSameHeight(from: Page.Layout, to: Page.Layout) {
    let one = Self.page("one", from)
    let others = [
      Self.page("two", to, hour: 7),
      Self.page("two", to, evening: 1),
    ]
    for other in others {
      let shown = turned(one, other, Self.evening, Self.evening, by: .tilt)
      #expect(shown.viewGoesOn)
      if to == .view || from != to || other.picture != nil { #expect(shown.pictures == 1) }
    }
  }

  @Test func fromAPageForReadingItsThereAtOnce() {
    for kind in Self.kinds {
      let (list, view) = (Self.page("list", .list), Self.page("view", kind))
      for shown in [
        turned(list, view, Self.evening, Self.evening), turned(view, list, Self.night, Self.night),
      ] {
        #expect(!shown.viewGoesOn && shown.pictures == 1)
      }
    }
  }

  /// The words stood on empty ground for two frames, and then the view came.
  @Test func theWordsDontComeBeforeTheirView() {
    for movement in [Movement.tilt, .step, .open, .rise, .dim] {
      let motion = movement.motion(MoveSettings())
      let brings = Leaving(motion, back: true, toView: true, bringsView: true)
      #expect(brings.wordsCome.from > brings.pictureGoes.from)
      #expect(brings.wordsCome.to >= brings.pictureGoes.to && brings.wordsCome.to < 0.35)
      let stays = Leaving(motion, back: true, toView: true)
      #expect(stays.wordsCome == (motion.wordsLeave, motion.seconds))
    }
  }

  /// The page that comes is asked for before it has been measured. Its view stays where the last one
  /// stood, and doesn't start for a third place in between.
  @Test func theViewWaitsForThePageToBeMeasured() {
    let (home, view) = (Self.page("one", .home), Self.page("two", .view))
    for height in [667.0, 852] {
      let room = Room(width: 375, height: height, safeTop: 0, safeBottom: 0, text: .large)
      let measured = MeasuredLand(height - 250, on: home)
      let stood = room.land(measured, on: home)
      #expect(stood.isTonights && stood.begins < measured.begins)
      #expect(room.land(measured, on: view) == stood)
      let own = MeasuredLand(height - 150, on: view)
      #expect(room.land(own, on: view) == own && !own.isTonights)
      // Tonight's land is where it always is, whatever came before.
      #expect(room.land(own, on: home) == stood)
      #expect(room.land(nil, on: view).begins == height && room.land(nil, on: home) == stood)
    }
  }
}
