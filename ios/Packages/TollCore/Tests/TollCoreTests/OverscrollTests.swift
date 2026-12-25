import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Pulling past the top (D154): the space above the sky has depth, far stars slower than near ones
/// and both slower than the sky's edge; with Reduce Motion it all comes down together.
struct OverscrollTests {
  let config = TollConfig.defaults

  /// Only a pull past the top counts; scrolling down or resting is no pull.
  @Test func pullOnlyPastTheTop() {
    #expect(Overscroll.pull(offset: -140, topInset: 59) == 81)
    #expect(Overscroll.pull(offset: -59, topInset: 59) == 0)
    #expect(Overscroll.pull(offset: 300, topInset: 59) == 0)
    #expect(Overscroll.pull(offset: -30, topInset: 0) == 30)
  }

  /// Far stars come down slower than near ones, and both slower than the edge, by their depth.
  @Test func depth() {
    for pull in [10.0, 80, 200] {
      let far = Overscroll.shift(pull: pull, near: false, reduceMotion: false)
      let near = Overscroll.shift(pull: pull, near: true, reduceMotion: false)
      #expect(far < near && near < pull)
      #expect(abs(far - pull * config.sky.overscrollFarDepth) < 1e-9)
    }
    #expect(Overscroll.shift(pull: 0, near: true, reduceMotion: false) == 0)
    #expect(Overscroll.shift(pull: -20, near: true, reduceMotion: false) == 0)
  }

  /// Reduce Motion: every layer comes down with the edge, so nothing moves against anything.
  @Test func reduceMotionIsStill() {
    for pull in [10.0, 80, 200] {
      #expect(Overscroll.shift(pull: pull, near: false, reduceMotion: true) == pull)
      #expect(Overscroll.shift(pull: pull, near: true, reduceMotion: true) == pull)
    }
  }

  /// Every star that shows is inside the gap: never below the sky's edge, so none sits on the sky.
  @Test func starsStayInTheGap() {
    let field = Overscroll.field()
    for pull in [1.0, 40, 120, 300] {
      for star in field {
        let y = Overscroll.y(star, pull: pull, reduceMotion: false)
        #expect(y < pull)
      }
      // A real pull shows some of both layers.
      if pull >= 120 {
        let shown = field.filter {
          let y = Overscroll.y($0, pull: pull, reduceMotion: false)
          return y >= 0 && y < pull
        }
        #expect(shown.contains { $0.near } && shown.contains { !$0.near })
      }
    }
  }

  /// The field is fixed, with the counts asked for, far stars fainter and smaller than near ones.
  @Test func fixedField() {
    let field = Overscroll.field()
    #expect(field == Overscroll.field())
    #expect(field.filter { !$0.near }.count == config.sky.overscrollFarStars)
    #expect(field.filter(\.near).count == config.sky.overscrollNearStars)
    let far = field.filter { !$0.near }
    let near = field.filter(\.near)
    #expect((far.map(\.brightness).max() ?? 1) < (near.map(\.brightness).max() ?? 0))
    #expect((far.map(\.radius).max() ?? 1) <= (near.map(\.radius).min() ?? 0) + 0.1)
  }
}
