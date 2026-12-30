import Alarm
import AlarmDevice
import CantSleepPages
import ContactsUI
import Diary
import Foundation
import Look
import Promises
import SavedFiles
import SavedFilesDevice
import Stage
import Start
import StartDevice
import StartKeepers
import UIKit
import Voice
import VoiceDevice
import WidgetsDevice
import WindowsOnPhone
import Words

/// What only the app can ask iPhone, since it alone loads the lock.
public struct LockAsks: Sendable {
  let screenTime: @Sendable () async -> Bool
  /// Read, never asked.
  let screenTimeNow: @Sendable () async -> Bool?
  let chooseApps: @Sendable () async -> AppChoice?

  let chooseAlwaysOpen: @Sendable () async -> AppChoice?
  let chooseDaytimeApps: @Sendable (UUID) async -> AppChoice?

  public init(
    screenTime: @escaping @Sendable () async -> Bool,
    screenTimeNow: @escaping @Sendable () async -> Bool?,
    chooseApps: @escaping @Sendable () async -> AppChoice?,
    chooseAlwaysOpen: @escaping @Sendable () async -> AppChoice?,
    chooseDaytimeApps: @escaping @Sendable (UUID) async -> AppChoice?
  ) {
    self.chooseAlwaysOpen = chooseAlwaysOpen
    self.chooseDaytimeApps = chooseDaytimeApps
    self.screenTime = screenTime
    self.screenTimeNow = screenTimeNow
    self.chooseApps = chooseApps
  }
}

/// What the pages need from the app: who keeps what they're told, and what asks iPhone.
@MainActor struct AppParts {
  let keepers: [any HostedPart]
  let phone: any AskingPhone
  let developers: DeveloperKeeper

  init(
    _ asks: LockAsks, files: any Filing, _ diary: Diary, places: any PlaceSensing,
    clock: @escaping () -> Date
  ) {
    let folder = Folders.onPhone(isApp: true)?.kept
    let (fill, words) = (Colors.mainButton, Colors.onMainButton)
    let alarms = Alarms(
      PhoneAlarms(
        words: AlarmWords(name: .current), tint: (fill.red, fill.green, fill.blue),
        onTint: (words.red, words.green, words.blue)))
    let ringing = Ringing()
    let found = PartContext(
      kept: folder, files: files, alarms: alarms, redraw: { WidgetButtons.redraw() },
      speaker: { topic in
        PhoneVoice.speaker(topic: topic, alarm: { ringing.alarm?.ring(near: $0) })
      }, chooseContact: { await ContactChoice.ask() }
    ).found
    ringing.alarm = found.lazy.compactMap { $0 as? AlarmKeeper }.first
    developers = DeveloperKeeper()
    let own: [any HostedPart] = [
      SetupKeeper(kept: folder, files: files), HealthKeeper(kept: folder, files: files),
      LockFeelKeeper(kept: folder, files: files, feel: feelOfLocking()), SharingKeeper(),
      developers,
      PlaceKeeper(places, clock: clock) { sky, now in
        let settings = found.lazy.compactMap { $0 as? SettingsPart }.first
        return await settings?.carryOut(.window(.setSky(sky)), at: now) == .done
      },
    ]
    keepers = own + found
    // Whatever a share left behind goes as the app opens.
    ShareFiles.clear()
    phone = AskingFromApp(asks: asks, diary: diary)
  }
}

/// The soft vibration, and the note for whoever turned it on.
@MainActor private func feelOfLocking() -> @MainActor (Bool, Bool) -> Void {
  let note = PhoneNote()
  return { vibrate, plays in
    if vibrate { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    if plays { note.play(LockNote.wave()) }
  }
}

/// The voice is quiet around an alarm. Both are made at once, so the voice looks for it when it speaks.
@MainActor private final class Ringing {
  weak var alarm: AlarmKeeper?
}

/// "For developers", the last row in Settings.
@MainActor final class DeveloperKeeper: Keeper {
  let part = NotBuilt.developerPart
  var changed: () -> Void = {}
  var open: () -> Void = {}

  func carryOut(_ command: OwnCommand) { open() }
  func write(into own: inout OwnState) { own.addDeveloperRow() }
  func forget() {}
}

/// The phone, with the questions that answer with more than yes or no.
private struct AskingFromApp: AskingPhone {
  let asks: LockAsks
  let diary: Diary
  private let phone = PhoneAsking()

  func ask(_ question: SystemQuestion) async -> Bool? {
    let answer = await answer(question)
    // Looked up at every return to the front, and nobody is asked anything.
    if question != .widgetGallery { diary.note(.iPhone(question, answer)) }
    return answer
  }

  private func answer(_ question: SystemQuestion) async -> Bool? {
    switch question {
    case .screenTime: return await asks.screenTime()
    // Only reached when `chooseApps` had nothing to hand over.
    case .chooseApps, .chooseAlwaysOpen: return false
    default: return await phone.ask(question)
    }
  }

  func chooseApps(_ question: SystemQuestion) async -> AppChoice? {
    let apps = question == .chooseApps ? await asks.chooseApps() : await asks.chooseAlwaysOpen()
    // With nothing chosen the question is asked again, above, and noted there.
    if apps != nil { diary.note(.iPhone(question, true)) }
    return apps
  }

  func chooseApps(for daytime: UUID) async -> AppChoice? {
    await asks.chooseDaytimeApps(daytime)
  }

  func already(_ question: SystemQuestion) async -> Bool? {
    question == .screenTime ? await asks.screenTimeNow() : await phone.already(question)
  }

  func call(_ number: String) async -> Bool { await phone.call(number) }
  func text(_ number: String) async -> Bool { await phone.text(number) }
  func open(_ link: URL) async -> Bool { await phone.open(link) }
  func share(_ shared: Shared) async { _ = await shareMade(shared) }

  /// A window is made into its file first, with something to see and a way to stop.
  @MainActor func shareMade(_ shared: Shared) async -> Bool {
    guard case .window(let window, let film) = shared else {
      await phone.share(shared)
      return true
    }
    let made: ShareMade? = await AppleSheet.ask { answer in
      MakingSheet(window, film: film, mark: ShareMark(), answer: answer)
    }
    guard case .file(let url) = made else {
      if case .failed = made { return false }
      return true
    }
    let _: Bool? = await AppleSheet.ask { answer in
      let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
      sheet.completionWithItemsHandler = { _, _, _, _ in answer(true) }
      return sheet
    }
    ShareFiles.clear()
    return true
  }
}

/// iPhone's own list of contacts. It needs no permission: the app is told only who was tapped.
@MainActor private final class ContactChoice: NSObject, @preconcurrency CNContactPickerDelegate {
  private var done: (@MainActor (SomeoneToCall?) -> Void)?
  private static var current: ContactChoice?

  static func ask() async -> SomeoneToCall? {
    guard current == nil else { return nil }
    let choice = ContactChoice()
    current = choice
    defer { current = nil }
    return await AppleSheet.ask { answer in
      choice.done = answer
      let picker = CNContactPickerViewController()
      picker.delegate = choice
      picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
      picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
      // With several numbers, the one to call is theirs to tap: the first may be an old one.
      picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
      return picker
    }
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
    choose(contact, contact.phoneNumbers.first?.value.stringValue)
  }

  func contactPicker(
    _ picker: CNContactPickerViewController, didSelect property: CNContactProperty
  ) {
    choose(property.contact, (property.value as? CNPhoneNumber)?.stringValue)
  }

  private func choose(_ contact: CNContact, _ number: String?) {
    let name = CNContactFormatter.string(from: contact, style: .fullName) ?? number ?? ""
    // Without a number they're still handed on, and the page says so.
    finish(SomeoneToCall(name: name, number: number ?? ""))
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) { finish(nil) }

  private func finish(_ person: SomeoneToCall?) {
    done?(person)
    done = nil
  }
}
