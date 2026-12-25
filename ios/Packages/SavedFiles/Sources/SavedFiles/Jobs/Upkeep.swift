import Foundation

/// Runs the jobs: after the app has opened, one at a time, away from the screen, and once a day. It can
/// be stopped between any two pieces, or be killed in the middle of one.
public actor Upkeep {
  struct Note: Codable, Sendable, Equatable {
    var first: Date
    var build: String
    /// When all of them had last been through.
    var ran: Date?
    /// The job at work. Found by the next run, it stopped the app.
    var trying: String?
    /// Not run again by this version.
    var gaveUp: Set<String> = []
  }

  private let jobs: [any Job]
  private let store: SavedStore<Note>
  private let build: String
  private var running: Task<Void, Never>?
  private var isOver = false
  private var isPaused = false
  private var isStopped: Bool { isOver || isPaused }

  /// Nil never happens for this file.
  public init?(_ jobs: [any Job], kept: URL, disk: any Disk = PhoneDisk()) {
    self.init(jobs, kept: kept, disk: disk, build: Attempt.Run.this.build)
  }

  init?(_ jobs: [any Job], kept: URL, disk: any Disk, build: String) {
    guard let store = SavedStore<Note>(.upkeep, in: kept, disk: disk) else { return nil }
    self.jobs = jobs
    self.store = store
    self.build = build
  }

  /// Comes back when there's nothing left to do today. Asked twice at once, it runs once.
  public func run(at now: Date) async {
    if running == nil {
      running = Task(priority: .utility) {
        await go(at: now)
        running = nil
      }
    }
    await running?.value
  }

  /// Nothing more is written once this comes back, and nothing begins again in this run of the app.
  public func stop() async {
    isOver = true
    await running?.value
  }

  /// Leaves off after this piece, for when the app is about to be put to sleep: one that's ended in its
  /// sleep looks like one that a job stopped. It goes on at the next `run`.
  public func pause() async {
    isPaused = true
    await running?.value
    isPaused = false
  }

  private func go(at now: Date) async {
    // "Delete everything" may have been through since.
    if isStopped { return }
    var note: Note
    switch store.read() {
    case .value(let kept), .part(let kept, _): note = kept
    case .nothing, .unreadable: note = Note(first: now, build: build)
    case .shut, .newer: return
    }
    if note.build != build {
      note = Note(first: note.first, build: build)
    } else if let job = note.trying {
      note.gaveUp.insert(job)
      note.trying = nil
    } else if let ran = note.ran, (0..<Numbers.jobsEvery).contains(now.timeIntervalSince(ran)) {
      return
    }
    // The clock was ahead when it was written.
    note.first = min(note.first, now)
    for job in jobs where !note.gaveUp.contains(job.name) {
      if isStopped { break }
      note.trying = job.name
      // Without the note nobody would know what stopped the app.
      guard store.write(note) == .saved else { return }
      while !isStopped, job.next(at: JobTime(now: now, first: note.first)) == .more {
        await Task.yield()
      }
      note.trying = nil
    }
    if !isStopped { note.ran = now }
    store.write(note)
  }
}
