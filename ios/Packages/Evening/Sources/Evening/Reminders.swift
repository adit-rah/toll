import Foundation

/// iPhone's Reminders, which is where a task with a time goes. The app itself never notifies about one.
public protocol Reminders: Sendable {
  /// The reminder's id, or nil if iPhone wouldn't take it.
  func add(_ text: String, at date: Date) async -> String?
  func remove(_ id: String) async
}
