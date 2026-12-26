import Promises
import Words

struct TasksWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let whatForTomorrow = Phrase("What do you need to do tomorrow?")
  let prompt = Phrase("Type them here")
  let sayInstead = Phrase("Say them instead")
  let makeList = Phrase("Make my list")
  let sayThem = Phrase("Say your tasks.")
  let listening = Phrase("Listening")
  let stop = Phrase("Stop and make my list")
  let typeInstead = Phrase("Type instead")
  let heardNothing = Phrase("Nothing was heard. Try again, or type them.")
  let cannotListen = Phrase("Speaking is off. You can type them.")
  let tapForTime = Phrase("Tap a task to add a reminder time.")
  let tomorrowMorning = Phrase("You’ll see these tomorrow morning.")
  let writeThemQuestion = Phrase("Write tomorrow’s tasks?")
  let writeThem = Phrase("Write them")
  let notTonight = Phrase("Not tonight")
  let noTime = Phrase("No time set")
  let saveTasks = Phrase("Save tasks")
  let nothingYet = Phrase("Nothing written for tomorrow.")
  let reminderTime = Phrase("Reminder time")
  let addReminder = Phrase("Add reminder")
  let noReminder = Phrase("No reminder")
  let deleteTask = Phrase("Delete task")
  let remindersOff = Phrase("Reminders is off. You can turn it on in Settings.")

  var onThePhone: Phrase {
    Phrase("\(name) turns them into a list on your iPhone, then deletes the recording.")
  }

  var lines: [Line] {
    let headlines = [whatForTomorrow, sayThem, writeThemQuestion]
    let text = [
      heardNothing, cannotListen, tapForTime, tomorrowMorning, nothingYet, remindersOff, onThePhone,
    ]
    let buttons =
      [sayInstead, makeList, stop, typeInstead, saveTasks, addReminder, noReminder, writeThem]
      + [notTonight]
    let labels = [prompt, listening, noTime, reminderTime, deleteTask]
    return headlines.map { Line($0, .headline) } + text.map { Line($0, .text) }
      + buttons.map { Line($0, .button) } + labels.map { Line($0, .label) }
  }
}
