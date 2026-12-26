import Diary
import Foundation
import Promises
import SavedFiles
import SavedFilesDevice
import Stage
import Start
import StartDevice
import SwiftUI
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
    let started = await NextLaunch.parts()
    let parts: [(AppPart, Bool)] = [
      (.lock, started?.lock != nil), (.plan, started?.plan != nil),
      (.messages, started?.messages != nil), (.friends, started?.friends != nil),
    ]
    let (disk, folders) = (disk, folders)
    let looks = await Task.detached { folders.map(disk.looks) ?? [] }.value
    return diary.report(
      StateNow(
        app: NextLaunch.version, iOS: UIDevice.current.systemVersion,
        up: parts.filter(\.1).map(\.0.rawValue), off: started?.off.map(\.rawValue) ?? [],
        standingIn: AppPart.standingIn.map(\.rawValue), files: looks, snapshot: snapshot))
  }
}

extension NextLaunch {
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

/// The last steps and how things stand, to read and to send.
struct WhatHappened: View {
  let host: any StageHost
  @State private var report: String?

  var body: some View {
    List {
      if let report {
        Section {
          ShareLink("Send the report", item: report)
        } footer: {
          Text(
            "It has the pages and buttons by name, the times, and which files are there. "
              + "It has nothing you typed or answered, and no names of people or apps.")
        }
        Section { Text(verbatim: report).textSelection(.enabled) }
      } else {
        ProgressView()
      }
    }
    .navigationTitle("What happened")
    .task { report = await NextLaunch.diary?.report(host.snapshot()) }
  }
}
