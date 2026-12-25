import CantSleepPages
import Foundation
import Promises
import StageRules
import StandIns
import Testing

@Suite struct HelpOrderTests {
  /// Where no button calls emergency services, only the sentence says to.
  @Test(arguments: ["Europe/Paris", "Asia/Kolkata"])
  func withNoButtonForItTheSentenceComesFirstAtEverySize(zone: String) throws {
    var person = People.losesTrack
    person.timeZone = zone
    let now = Snapshot.standIn(person, at: TimeOfDay(1, 14))
    let help = PageID("help")
    let page = CantSleepFlow.page(help, CantSleepFlow.start(help, now), now)
    #expect(page.lead == nil && !page.others.contains { $0.id == "emergency" })
    for text in TextSize.allCases {
      let arranged = Arrangement.of(page, LightLevel.of(page, now), text)
      let said = Reading.page(page, arranged).map(\.label)
      let sentence = try #require(said.firstIndex { $0.contains("in danger") })
      let button = try #require(said.firstIndex(of: "Find a helpline"))
      #expect(sentence < button, "\(text)")
    }
  }
}
