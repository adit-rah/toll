import Foundation
import Pages
import Promises
import Words

extension PageID {
  public static let factsFrom = PageID("facts-from")
}

/// Where each thing the app says about sleep comes from, with who was studied beside it.
public enum Studies: Feature {
  public static let pages: [PageID] = [.factsFrom]
  public struct State: Equatable, Sendable {}

  static let words = StudyWords()

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    // A list of reading, and every row opens a bright web page. It keeps until morning.
    let isNight = now.lock.isNight
    let studies: [Part] = Study.Topic.allCases.flatMap { topic -> [Part] in
      let rows = Study.all(now).filter { $0.topic == topic }.map {
        Row(
          $0.id.rawValue, Phrase($0.says), detail: words.who($0.id),
          end: $0.link == nil ? .nothing(nil) : .leaves(.opensSite))
      }
      return rows.isEmpty ? [] : [.heading(words.heading(topic)), .rows(rows)]
    }
    return Page(
      id, .list, wayOut: .back, title: words.factsFrom, lead: words.lead,
      parts: [
        .bullets([words.fromYou, words.fromStudies, words.sayHowSure]),
        .words(isNight ? words.inTheMorning : words.tapOne),
      ] + (isNight ? [] : studies))
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap(let id):
      Study.ID(rawValue: id).flatMap { Study($0).link }.map { [.openLink($0)] } ?? []
    case .leftAlone: now.lock.isNight ? [.fade] : []
    default: []
    }
  }
}

/// A sentence of the app's and the study it rests on.
struct Study: Sendable, Equatable, Identifiable {
  enum Topic: Sendable, CaseIterable { case coffee, light, sleep }

  enum ID: String, Sendable, CaseIterable {
    case nineHours, smallCup, daylight, brightLight, lowLight, earlierNight, nightsPass, getUp
    case askAboutCBT
  }

  let id: ID
  let topic: Topic
  let says: String
  let link: URL?
  /// Someone in one of these isn't told the sentence, here or anywhere else.
  let keptFrom: Situation
  /// False for a sentence about mornings and nights, which someone who sleeps by day doesn't have.
  let fitsDaySleep: Bool

  static func all(_ now: Snapshot) -> [Study] {
    let sleepsInDay = Stop.sleepsInDay(now)
    return ID.allCases.map(Study.init).filter {
      now.situation.isDisjoint(with: $0.keptFrom) && ($0.fitsDaySleep || !sleepsInDay)
    }
  }

  private init(
    _ id: ID, _ topic: Topic, _ says: String, _ link: String, keptFrom: Situation = [],
    fitsDaySleep: Bool = false
  ) {
    self.id = id
    self.topic = topic
    self.says = says
    self.link = URL(string: link)
    self.keptFrom = keptFrom
    self.fitsDaySleep = fitsDaySleep
  }

  init(_ id: ID) {
    self =
      switch id {
      case .nineHours:
        Study(
          id, .coffee, Said.nineHours, "https://doi.org/10.1016/j.smrv.2023.101764",
          fitsDaySleep: true)
      case .smallCup:
        Study(
          id, .coffee, Said.smallCup, "https://pmc.ncbi.nlm.nih.gov/articles/PMC11985402/")
      case .daylight:
        Study(
          id, .light, Said.daylight, "https://doi.org/10.1016/j.sleh.2018.09.006",
          keptFrom: .healthCaution)
      case .brightLight:
        Study(id, .light, Said.brightLight, "https://doi.org/10.1038/s41598-020-75622-4")
      case .lowLight:
        Study(id, .light, Said.lowLight, "https://doi.org/10.1371/journal.pbio.3001571")
      case .earlierNight:
        Study(
          id, .sleep, Said.earlierNight, "https://doi.org/10.1542/peds.2022-060607",
          keptFrom: Stop.noSleepTimes.union(Stop.noAdvice))
      case .nightsPass:
        Study(
          id, .sleep, Said.nightsPass, "https://pmc.ncbi.nlm.nih.gov/articles/PMC7294401/",
          keptFrom: Stop.noSleepTimes)
      case .getUp:
        Study(
          id, .sleep, Said.getUp, "https://doi.org/10.1111/jsr.14002", keptFrom: .healthCaution,
          fitsDaySleep: true)
      case .askAboutCBT:
        Study(
          id, .sleep, Said.askAboutCBT, "https://doi.org/10.1111/jsr.14035", fitsDaySleep: true)
      }
  }
}
