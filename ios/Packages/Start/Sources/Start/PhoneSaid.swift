import Foundation
import Promises
import SavedFiles

/// What iPhone last answered to the questions of every opening. The first page goes by this, since iPhone
/// may take its time.
public struct PhoneSaid: Codable, Sendable, Equatable {
  /// By the question's own name. One that isn't here was never answered.
  public var allowed: [String: Bool] = [:]
  /// Health was chosen before the app read all it does now.
  public var healthHasMore = false

  public init() {}
  init(_ allowed: [SystemQuestion: Bool], healthHasMore: Bool) {
    for question in Self.questions { self.allowed[question.rawValue] = allowed[question] }
    self.healthHasMore = healthHasMore
  }

  static let questions: [SystemQuestion] = [.widgetGallery, .screenTime, .notifications, .health]

  var answers: [SystemQuestion: Bool] {
    Self.questions.reduce(into: [:]) { $0[$1] = allowed[$1.rawValue] }
  }
}

/// Whether someone has a page in front of them in this run of the app. What can wait for that asks here.
@MainActor final class FirstPage {
  private(set) var isUp = false
  private var waiting: [Int: CheckedContinuation<Void, Never>] = [:]
  private var last = 0

  nonisolated init() {}

  func isShown() {
    isUp = true
    for one in waiting.values { one.resume() }
    waiting = [:]
  }

  /// Comes back once it's there, or after `limit`: there may never be one.
  func shown(within limit: Duration) async {
    guard !isUp else { return }
    last += 1
    let id = last
    let late = Task {
      try? await Task.sleep(for: limit)
      waiting.removeValue(forKey: id)?.resume()
    }
    await withCheckedContinuation { waiting[id] = $0 }
    late.cancel()
  }
}
