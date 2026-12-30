import Foundation

/// What the share sheet is given. Each says what's in it, so nothing else can slip out.
public enum Shared: Sendable, Equatable {
  case window(WindowID, film: Bool)
  case invitation(URL)
  /// Notes for a doctor, line by line, after they've removed what they want to.
  case notes([String])
  /// A file of theirs, by its name in the list of files, after they've read it.
  case file(String)
  /// What went wrong, line by line, exactly as the page showed it.
  case report([String])
}

/// The questions iPhone asks, and the pages it draws itself.
///
/// A permission is asked for the moment it's first needed and never before, which is when
/// `Snapshot.allowed` has no answer for it. A no stays there, and the feature carries on without it:
/// typing instead of speaking, or a task with no reminder.
public enum SystemQuestion: String, Sendable, Equatable, CaseIterable {
  case health, screenTime, notifications, alarms, calendar, location, microphone
  /// For a task they give a time. Speaking their tasks needs `speech` as well as `microphone`.
  case reminders, speech
  case chooseApps, chooseAlwaysOpen, chooseContact, pay, widgetGallery, systemSettings
}
