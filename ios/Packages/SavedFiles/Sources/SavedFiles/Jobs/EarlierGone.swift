import EarlierFiles
import Foundation
import Promises

/// Removes the earlier app's files, a good while after everything in them has come over. If that can't
/// be shown they all stay, until "Delete everything".
public struct EarlierGone: Job {
  public let name = "earlierGone"
  private let folders: Folders
  private let calendar: Calendar
  private let hasLock: @Sendable () -> Bool
  private let disk: any Disk

  /// `hasLock` is whether this version's lock has begun and can be read.
  public init(
    folders: Folders, calendar: Calendar, disk: any Disk = PhoneDisk(),
    hasLock: @escaping @Sendable () -> Bool
  ) {
    self.folders = folders
    self.calendar = calendar
    self.disk = disk
    self.hasLock = hasLock
  }

  public func next(at time: JobTime) -> Went {
    guard time.now.timeIntervalSince(time.first) > Numbers.earlierLasts else { return .done }
    let files = files()
    guard let next = files.first else { return .done }
    guard hasLock(), hasCome(at: time.now) else { return .notNow }
    return (try? disk.remove(next)) == nil ? .notNow : .more
  }

  /// What says whether the rest has come over goes last.
  private func files() -> [URL] {
    let all = [Saved.Place.own, .shared].flatMap { place -> [URL] in
      guard let folder = folders.folder(for: place) else { return [] }
      return (disk.names(in: folder) ?? []).sorted().compactMap { name in
        let age = Saved.owner(ofFileNamed: name, in: place)?.age
        return age == nil || age == .now ? nil : folder.appendingPathComponent(name)
      }
    }
    let state = folders.shared.appendingPathComponent(EarlierNames.state)
    return all.filter { $0 != state } + all.filter { $0 == state }
  }

  private func hasCome(at now: Date) -> Bool {
    let earlier = EarlierFolder(shared: folders.shared, disk: disk)
    guard case .app = earlier.read(copies: [], in: calendar),
      let nights = earlier.nights(copies: [], in: calendar),
      let all = NightsFile(kept: folders.kept, disk: disk)?.read(), all.hasEarlier
    else { return false }
    let here = Set(all.records.map(\.night))
    // A night that hasn't been never came over, and one that can't have been doesn't have to.
    let tonight = Night(containing: now, in: calendar)
    return nights.allSatisfy { here.contains($0.night) || $0.night > tonight || !$0.canBeTrue }
  }
}
