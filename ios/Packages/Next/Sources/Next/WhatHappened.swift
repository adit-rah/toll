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

/// The diary on this iPhone, and the file it's put in as the app leaves the front. Nothing waits for it,
/// and what it can't read or write it lets go.
@MainActor final class DiaryKeeping {
  let diary: Diary
  let disk: DiaryDisk
  private let folders = Folders.onPhone(isApp: true)
  private var files: (any Filing)?

  init(_ clock: @escaping @Sendable () -> Date) {
    diary = Diary(clock: clock)
    disk = DiaryDisk(PlainFiles().disk, diary)
    diary.note(.started)
  }

  /// `files` is the app's own way to its disk, which "Delete everything" shuts.
  func begin(_ files: any Filing) {
    self.files = files
    onItsOwn { $0.readEarlier(in: $1, $2) }
  }

  func leave() {
    diary.note(.left)
    onItsOwn { $0.save(in: $1, $2) }
  }

  private func onItsOwn(_ work: @escaping @Sendable (Diary, Folders, any Disk) -> Void) {
    guard let folders, let files else { return }
    let diary = diary
    Task.detached(priority: .utility) { work(diary, folders, files.disk) }
  }

  func report(_ snapshot: Snapshot) async -> String {
    let started = await NextLaunch.parts()
    let parts: [(AppPart, Bool)] = [
      (.lock, started?.lock != nil), (.plan, started?.plan != nil),
      (.messages, started?.messages != nil), (.friends, started?.friends != nil),
    ]
    let (disk, folders) = (disk, folders)
    let looks = await Task.detached { folders.map(disk.looks) ?? [] }.value
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "?"
    let build = info?["CFBundleVersion"] as? String ?? "?"
    return diary.report(
      StateNow(
        app: "\(version) (\(build))", iOS: UIDevice.current.systemVersion,
        up: parts.filter(\.1).map(\.0.rawValue), off: started?.off.map(\.rawValue) ?? [],
        standingIn: AppPart.standingIn.map(\.rawValue), files: looks, snapshot: snapshot))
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
