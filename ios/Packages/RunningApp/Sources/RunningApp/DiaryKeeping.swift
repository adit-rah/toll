import Diary
import Foundation
import Promises
import SavedFiles
import SavedFilesDevice
import Start
import StartDevice
import UIKit

/// The diary on this iPhone, and the file each step goes into. Nothing waits for it, and what it can't
/// read or write it lets go.
@MainActor final class DiaryKeeping {
  let diary: Diary
  let disk: DiaryDisk
  private let folders = Folders.onPhone(isApp: true)

  init(_ clock: @escaping @Sendable () -> Date) {
    diary = Diary(clock: clock)
    disk = DiaryDisk(PlainFiles().disk, diary)
    diary.note(.started)
  }

  /// `files` is the app's own way to its disk, which "Delete everything" shuts.
  func begin(_ files: any Filing) { diary.begin(in: .cachesDirectory, files.disk) }

  func report(_ snapshot: Snapshot) async -> String {
    let started = await AppRun.parts()
    let parts: [(AppPart, Bool)] = [
      (.lock, started?.lock != nil), (.plan, started?.plan != nil),
      (.messages, started?.messages != nil), (.friends, started?.friends != nil),
    ]
    let (disk, folders) = (disk, folders)
    let looks = await Task.detached { folders.map(disk.looks) ?? [] }.value
    return diary.report(
      StateNow(
        app: AppRun.version, iOS: UIDevice.current.systemVersion,
        up: parts.filter(\.1).map(\.0.rawValue), off: started?.off.map(\.rawValue) ?? [],
        standingIn: AppPart.standingIn.map(\.rawValue), files: looks, snapshot: snapshot))
  }
}

extension AppRun {
  static nonisolated var version: String {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "?"
    return "\(version) (\(info?["CFBundleVersion"] as? String ?? "?"))"
  }

  /// For the bare page: what the runs before it did. It starts nothing and makes no part of the app, and
  /// it reads the diary's file and no other.
  public static func lastSteps(at now: Date) async -> String {
    let iOS = UIDevice.current.systemVersion
    return await Task.detached {
      Diary.reportOfEarlierRuns(
        app: version, iOS: iOS, in: .cachesDirectory, PlainFiles().disk, at: now,
        .autoupdatingCurrent)
    }.value
  }
}
