import Promises

extension LockSettingsWords {
  var onlyAtHome: Phrase { "Only at home".phrase }
  var homeName: String { "Home" }
  var onlyChecks: Phrase {
    "\(name.text) checks only whether you’re home. Your location stays on your iPhone.".phrase
  }
  var awayStaysOpen: Phrase { "Away from home, apps don’t lock at night.".phrase }
  var onlyHomeKept: Phrase { "Only home is saved. Never where you’ve been.".phrase }
  var beAtHome: Phrase { "Do this while you’re at home.".phrase }
  var turnOnHere: Phrase { "I’m home. Turn on".phrase }
  var appsLockAtHome: Phrase { "On. Apps lock only at home.".phrase }
  var lockEverywhere: Phrase { "On, but apps lock wherever you are for now.".phrase }
  var needsAlways: Phrase {
    "Set location to Always, with Precise Location on, to lock only at home.".phrase
  }
  var locationIsOff: Phrase { "Location is off for \(name.text) in iPhone’s settings.".phrase }
  var homeNotSet: Phrase { "Home isn’t set on this iPhone.".phrase }
  var setHomeHere: Phrase { "Set home where I am now".phrase }
  var turnItOff: Phrase { "Turn off".phrase }
  var openSettings: Phrase { "Open iPhone’s settings".phrase }
  var changeAfter: Phrase { "You can change this after apps unlock.".phrase }
  var couldNotTell: Phrase { "iPhone couldn’t tell where you are. Try again near a window.".phrase }
}
