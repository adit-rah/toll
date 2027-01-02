#if canImport(SwiftUI)
  import SwiftUI
  import WindowDevice
  import WindowEngine

  /// What a view's life needs besides its picture.
  struct Life {
    /// How far its clock is from the phone's: a film of another hour.
    var clock: TimeInterval = 0
    /// Nobody can see it now, so nothing is worked out.
    var paused = false
    /// Whether it gives way as the phone is tilted.
    var tilts = false
  }

  /// The clouds, each drawn once. From then on only where it is changes.
  struct CloudsView: View {
    let clouds: [Cloud]
    let life: Life

    var body: some View {
      TimelineView(
        .animation(
          minimumInterval: 1 / WindowEngine.framesPerSecond,
          paused: life.paused || !clouds.contains { $0.moves })
      ) { CloudsNow(clouds: clouds, date: $0.date, life: life) }
    }
  }

  struct CloudsNow: View {
    let clouds: [Cloud]
    let date: Date
    let life: Life

    var body: some View {
      let seconds = date.timeIntervalSince1970 + life.clock
      ZStack(alignment: .topLeading) {
        Color.clear
        ForEach(clouds) { cloud in
          Shapes(
            elements: cloud.drawn, mask: nil, origin: CGPoint(x: cloud.box.x, y: cloud.box.y)
          )
          .equatable()
          .frame(width: cloud.box.width, height: cloud.box.height)
          .modifier(Leans(points: Tilt.cloud(cloud), tilts: life.tilts))
          .modifier(Shifted(x: cloud.x(at: seconds) + cloud.box.x, by: cloud.box.y))
        }
      }
    }
  }

  /// The living thing in a canvas of its own, no bigger than the ground it covers, so little is drawn
  /// again each time.
  struct LivingView: View {
    let living: Living
    let mask: Outline?
    let life: Life

    var body: some View {
      TimelineView(
        .animation(
          minimumInterval: 1 / WindowEngine.framesPerSecond, paused: life.paused || !living.moves)
      ) { LivingNow(living: living, mask: mask, date: $0.date, life: life) }
    }
  }

  struct LivingNow: View {
    let living: Living
    let mask: Outline?
    let date: Date
    let life: Life

    var body: some View {
      let area = living.area
      // At its own few frames a second, also where something else is drawn at more.
      let frames = WindowEngine.framesPerSecond
      let seconds = ((date.timeIntervalSince1970 + life.clock) * frames).rounded(.down) / frames
      Shapes(
        elements: Batches.joined(living.elements(at: seconds)), mask: mask,
        origin: CGPoint(x: area.x, y: area.y)
      )
      .equatable()
      .frame(width: area.width, height: area.height)
      .position(x: area.midX, y: area.midY)
    }
  }

  /// A bird, or the light of a plane, in a canvas as small as it is. It sleeps until the next one comes.
  struct PassingView: View {
    let passing: Passing
    let life: Life

    var body: some View {
      TimelineView(Comings(passing: passing, clock: life.clock, paused: life.paused)) {
        PassingNow(passing: passing, date: $0.date, life: life)
      }
    }
  }

  struct PassingNow: View {
    let passing: Passing
    let date: Date
    let life: Life

    var body: some View {
      let seconds = date.timeIntervalSince1970 + life.clock
      ZStack(alignment: .topLeading) {
        Color.clear
        if let box = passing.box(at: seconds) {
          Shapes(
            elements: passing.elements(at: seconds), mask: nil,
            origin: CGPoint(x: box.x, y: box.y)
          )
          .frame(width: box.width, height: box.height)
          .modifier(Shifted(x: box.x, by: box.y))
        }
      }
    }
  }

  private struct Comings: TimelineSchedule {
    let passing: Passing
    let clock: TimeInterval
    let paused: Bool

    func entries(from start: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
      var next: Date? = start
      return AnyIterator {
        let now = next
        next = paused ? nil : now.map(after)
        return now
      }
    }

    private func after(_ date: Date) -> Date {
      let seconds = date.timeIntervalSince1970 + clock
      if passing.isOut(at: seconds) {
        return date.addingTimeInterval(1 / passing.framesPerSecond)
      }
      return date.addingTimeInterval(max(0.05, passing.comes(after: seconds) - seconds))
    }
  }

  /// Gives way a little as the phone is tilted. Only this reads the sensor, so the picture under it isn't
  /// worked out again.
  struct Leans: ViewModifier {
    let points: Double
    let tilts: Bool
    /// Land reaches from edge to edge, so it's a little wider than the picture and shows none.
    var widens = false

    func body(content: Content) -> some View {
      content
        .scaleEffect(x: widens && tilts ? 1 + points * 2.6 / 390 : 1)
        .modifier(Shifted(x: tilts ? TiltSensor.shared.lean * points : 0, by: 0))
    }
  }
#endif
