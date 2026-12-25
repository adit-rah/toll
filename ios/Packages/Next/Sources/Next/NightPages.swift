import CantSleepPages
import ContactsUI
import Foundation
import Promises
import SavedFiles
import SavedFilesDevice
import Start
import StartDevice
import StartKeepers
import UIKit
import Voice
import VoiceDevice

/// What the night pages need from the app: the voice, and someone to call.
@MainActor struct NightPages {
  let keepers: [any Keeper]
  let phone: any AskingPhone

  init() {
    let choices = NightChoices(kept: Folders.onPhone(isApp: true)?.kept)
    let help = HelpKeeper(choices)
    // No alarm to be quiet before: the app doesn't set one yet.
    let voice = VoiceKeeper(choices) { PhoneVoice.speaker(topic: $0, alarm: { _ in nil }) }
    keepers = [help, voice]
    phone = AskingWithContacts(help: help)
  }
}

/// The phone, and its contacts, which answer with a person and not only yes or no.
private struct AskingWithContacts: AskingPhone {
  let help: HelpKeeper
  private let phone = PhoneAsking()

  func ask(_ question: SystemQuestion) async -> Bool? {
    guard question == .chooseContact else { return await phone.ask(question) }
    let person = await ContactChoice.ask()
    await help.pick(person)
    return person != nil
  }

  func call(_ number: String) async { await phone.call(number) }
  func text(_ number: String) async { await phone.text(number) }
  func open(_ link: URL) async { await phone.open(link) }
  func share(_ shared: Shared) async { await phone.share(shared) }
}

/// iPhone's own list of contacts. It needs no permission: the app is told only who was tapped.
@MainActor private final class ContactChoice: NSObject, @preconcurrency CNContactPickerDelegate {
  private var done: ((SomeoneToCall?) -> Void)?
  private static var current: ContactChoice?

  static func ask() async -> SomeoneToCall? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    var top = scenes.compactMap { $0.keyWindow?.rootViewController }.first
    while let shown = top?.presentedViewController { top = shown }
    guard let top, current == nil else { return nil }
    let choice = ContactChoice()
    current = choice
    let picker = CNContactPickerViewController()
    picker.delegate = choice
    picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
    picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
    // With several numbers, the one to call is theirs to tap: the first may be an old one.
    picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
    return await withCheckedContinuation { waiting in
      choice.done = { waiting.resume(returning: $0) }
      top.present(picker, animated: true)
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
    finish(number.map { SomeoneToCall(name: name, number: $0) })
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) { finish(nil) }

  private func finish(_ person: SomeoneToCall?) {
    done?(person)
    done = nil
    Self.current = nil
  }
}
