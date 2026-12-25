#if canImport(SwiftUI)
  import Look
  import Promises
  import SwiftUI

  /// A plain sky and land with the one light, for wherever the window engine isn't plugged in.
  public struct PlainBackdrop: View {
    let backdrop: StageBackdrop

    public init(_ backdrop: StageBackdrop) { self.backdrop = backdrop }

    private enum Sky { case day, evening, night }

    private var sky: Sky {
      let calendar = backdrop.snapshot.calendar
      var hour = calendar.component(.hour, from: backdrop.snapshot.now)
      switch backdrop.picture {
      case .friend(let friend):
        return friend.hour == .night ? .night : friend.hour == .evening ? .evening : .day
      case .window(_, at: let time): hour = time.hour
      case nil: if backdrop.snapshot.lock.isNight { return .night }
      }
      return hour >= 7 && hour < 17 ? .day : .evening
    }

    private var colors: [Color] {
      switch sky {
      case .day: [Colors.dataSecond.color, Colors.text.color]
      case .evening: [Colors.textOnDaySky.color, Colors.dataSecond.opacity(0.6).color]
      case .night: [Colors.lockedPage.color, Colors.textOnDaySky.color]
      }
    }

    private var land: Color {
      sky == .night ? Colors.lockedPage.color : Colors.listPage.color
    }

    private var lightIsUp: Bool {
      if case .friend(let friend) = backdrop.picture { return friend.lightIsOn }
      return sky != .night
    }

    public var body: some View {
      GeometryReader { space in
        let size = space.size
        ZStack(alignment: .topLeading) {
          LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
          if lightIsUp {
            let width = min(Metrics.Light.width, size.width * 0.18)
            RoundedRectangle(cornerRadius: Metrics.Light.corner)
              .fill(Colors.text.color)
              .frame(width: width, height: width * Metrics.Light.height / Metrics.Light.width)
              .offset(
                x: size.width * Metrics.Light.center - width / 2,
                // Under the status bar on a short picture, and no lower than it's drawn on a tall one.
                y: max(size.height * 0.14, min(64, size.height * 0.3)) + backdrop.pulled)
          }
          land.frame(height: size.height * 0.36).offset(y: size.height * 0.64)
        }
      }
      .accessibilityHidden(true)
    }
  }
#endif
