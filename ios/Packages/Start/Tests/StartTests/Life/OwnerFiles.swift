// Files as v0.4.0 and v0.4.1 wrote them on a made-up iPhone: setup left on the apps page (a), and
// setup finished with no apps kept (b). "lockdisk~" is what the lock keeps.
// swift-format-ignore-file
import Foundation

@testable import LockRules
let ownerFiles: [String: [String: String]] = [
  "v40-a": [
    "lockdisk~lock-spare.json": #"{}"#,
    "lockdisk~lock.json": #"{"schema":1,"value":{"daytimeAppsVoid":[],"places":[],"later":[],"counted":[],"daytime":[],"phone":"this","skippedToday":[],"daytimeAppsGone":[],"countedByDay":[],"access":"allowed","rules":{"onlyAtHome":false,"unlocksAWeek":3},"daytimeApps":[],"timers":{"running":[],"refused":[],"doubts":{}},"laterApps":[],"clock":{"at":794278800,"ticks":{"seconds":0,"boot":"one"}},"appsVoid":false,"nights":[],"zone":"America\/Toronto","apps":{"count":0},"said":[],"seen":[],"daytimeOn":[],"faults":[],"appsReadable":false,"past":{"choices":[],"pauses":[],"ended":[]}}}"#,
    "plan.json": #"{"added":[],"answers":{"keepsUp":["losesTrack"]},"days":[],"history":[],"moves":{"earlier":0,"saidAsFar":false,"steps":0,"wentBack":false},"own":{},"removed":[],"schema":1,"situations":[],"testRunning":false,"unsure":[],"waits":{"askedWeekend":false,"declined":{},"kept":{},"steadyMornings":false},"zone":"America\/Toronto"}"#,
    "setup.json": #"{"schema":1,"value":{"answered":true,"finished":false,"justTheLock":false,"keepsUp":["losesTrack"],"owesThePlan":false,"page":"setup-apps","sawApps":false,"sentLocks":false,"sentWeekend":false,"sleepsInDay":false,"week":{"asleep":{"minutes":1410},"awake":{"minutes":420}}}}"#,
  ],
  "v40-b": [
    "lockdisk~lock-spare.json": #"{}"#,
    "lockdisk~lock.json": #"{"schema":1,"value":{"daytimeAppsVoid":[],"appsReadable":false,"places":[],"daytimeAppsGone":[],"appsVoid":false,"freeUntil":794278800,"daytimeOn":[],"rules":{"onlyAtHome":false,"unlocksAWeek":3},"zone":"America\/Toronto","clock":{"ticks":{"boot":"one","seconds":0},"at":794278800},"said":[],"faults":[],"access":"allowed","apps":{"count":0},"past":{"pauses":[],"ended":[],"choices":[]},"later":[],"laterApps":[],"timers":{"running":[{"since":794278800,"timer":{"name":"check.0701-1201","hours":{"daily":{"from":{"minutes":421},"to":{"minutes":721}}}}},{"since":794278800,"timer":{"hours":{"daily":{"to":{"minutes":420},"from":{"minutes":1380}}},"secondLook":10,"name":"night.2300-0700"}},{"since":794278800,"timer":{"name":"midday","hours":{"daily":{"to":{"minutes":1080},"from":{"minutes":721}}}}}],"refused":[],"doubts":{}},"counted":[],"seen":[],"skippedToday":[],"usual":{"byWeekday":{"6":{"unlock":{"minutes":420},"byHand":false,"lock":{"minutes":1380}},"1":{"unlock":{"minutes":420},"byHand":false,"lock":{"minutes":1380}},"5":{"unlock":{"minutes":420},"byHand":false,"lock":{"minutes":1380}},"3":{"unlock":{"minutes":420},"byHand":false,"lock":{"minutes":1380}},"2":{"unlock":{"minutes":420},"byHand":false,"lock":{"minutes":1380}},"7":{"unlock":{"minutes":420},"byHand":false,"lock":{"minutes":1380}},"4":{"unlock":{"minutes":420},"byHand":false,"lock":{"minutes":1380}}}},"daytimeApps":[],"phone":"this","daytime":[],"countedByDay":[],"nights":[]}}"#,
    "plan.json": #"{"added":[],"answers":{"keepsUp":["losesTrack"]},"days":[],"history":[{"after":{"minutes":1380},"at":794278800,"what":{"started":{"lock":{"minutes":1380}}}}],"moves":{"earlier":0,"reference":{"minutes":1410},"saidAsFar":false,"steps":0,"wentBack":false},"own":{},"removed":[],"schema":1,"situations":[],"started":{"day":3,"month":3,"year":2026},"testRunning":false,"typed":{"week":{"asleep":{"minutes":1410},"awake":{"minutes":420}}},"unsure":[],"waits":{"askedWeekend":false,"declined":{},"kept":{},"steadyMornings":false},"zone":"America\/Toronto"}"#,
    "settings.json": #"{"schema":1,"value":{"daytime":[],"phone":"729492BD-B4AC-4C17-8E31-AF1E4E9D6476","rules":{"onlyAtHome":false,"unlocksAWeek":3},"usual":{"byWeekday":{"1":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"2":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"3":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"4":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"5":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"6":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"7":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}}}}}}"#,
    "setup.json": #"{"schema":1,"value":{"answered":true,"finished":true,"justTheLock":false,"keepsUp":["losesTrack"],"owesThePlan":false,"page":"setup-plan","sawApps":true,"sentLocks":false,"sentWeekend":false,"sleepsInDay":false,"week":{"asleep":{"minutes":1410},"awake":{"minutes":420}}}}"#,
  ],
  "v41-a": [
    "lockdisk~lock-spare.json": #"{}"#,
    "lockdisk~lock.json": #"{"schema":1,"value":{"faults":[],"laterApps":[],"appsVoid":false,"skippedToday":[],"nights":[],"daytimeAppsVoid":[],"appsReadable":false,"past":{"ended":[],"pauses":[],"choices":[]},"places":[],"countedByDay":[],"clock":{"ticks":{"boot":"one","seconds":0},"at":794278800},"counted":[],"daytimeApps":[],"timers":{"running":[],"refused":[],"doubts":{}},"apps":{"count":0},"daytime":[],"later":[],"zone":"America\/Toronto","access":"allowed","said":[],"seen":[],"daytimeAppsGone":[],"daytimeOn":[],"rules":{"unlocksAWeek":3,"onlyAtHome":false},"phone":"this"}}"#,
    "plan.json": #"{"added":[],"answers":{"keepsUp":["losesTrack"]},"days":[],"history":[],"moves":{"earlier":0,"saidAsFar":false,"steps":0,"wentBack":false},"own":{},"removed":[],"schema":1,"situations":[],"testRunning":false,"unsure":[],"waits":{"askedWeekend":false,"declined":{},"kept":{},"steadyMornings":false},"zone":"America\/Toronto"}"#,
    "setup.json": #"{"schema":1,"value":{"answered":true,"finished":false,"justTheLock":false,"keepsUp":["losesTrack"],"owesThePlan":false,"page":"setup-apps","sawApps":false,"sentLocks":false,"sentWeekend":false,"sleepsInDay":false,"week":{"asleep":{"minutes":1410},"awake":{"minutes":420}}}}"#,
  ],
  "v41-b": [
    "lockdisk~lock-spare.json": #"{}"#,
    "lockdisk~lock.json": #"{"schema":1,"value":{"places":[],"timers":{"refused":[],"doubts":{},"running":[{"timer":{"name":"check.0701-1201","hours":{"daily":{"from":{"minutes":421},"to":{"minutes":721}}}},"since":794278800},{"timer":{"hours":{"daily":{"from":{"minutes":1380},"to":{"minutes":420}}},"secondLook":10,"name":"night.2300-0700"},"since":794278800},{"timer":{"name":"midday","hours":{"daily":{"from":{"minutes":721},"to":{"minutes":1080}}}},"since":794278800}]},"zone":"America\/Toronto","usual":{"byWeekday":{"7":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"2":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"4":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"5":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"6":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"3":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"1":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}}}},"seen":[],"daytime":[],"skippedToday":[],"said":[],"access":"allowed","nights":[],"clock":{"ticks":{"seconds":0,"boot":"one"},"at":794278800},"past":{"choices":[],"pauses":[],"ended":[]},"freeUntil":794278800,"laterApps":[],"daytimeAppsGone":[],"later":[],"daytimeApps":[],"rules":{"unlocksAWeek":3,"onlyAtHome":false},"daytimeAppsVoid":[],"apps":{"count":0},"countedByDay":[],"appsReadable":false,"faults":[],"counted":[],"phone":"this","appsVoid":false,"daytimeOn":[]}}"#,
    "plan.json": #"{"added":[],"answers":{"keepsUp":["losesTrack"]},"days":[],"history":[{"after":{"minutes":1380},"at":794278800,"what":{"started":{"lock":{"minutes":1380}}}}],"long":{"began":{"day":3,"month":3,"year":2026},"closed":false,"nights":[]},"moves":{"earlier":0,"reference":{"minutes":1410},"saidAsFar":false,"steps":0,"wentBack":false},"own":{},"removed":[],"schema":1,"situations":[],"started":{"day":3,"month":3,"year":2026},"testRunning":false,"typed":{"week":{"asleep":{"minutes":1410},"awake":{"minutes":420}}},"unsure":[],"waits":{"askedWeekend":false,"declined":{},"kept":{},"steadyMornings":false},"zone":"America\/Toronto"}"#,
    "settings.json": #"{"schema":1,"value":{"daytime":[],"phone":"E9AC6620-2FF7-4324-8913-9AF4D0FE980E","rules":{"onlyAtHome":false,"unlocksAWeek":3},"usual":{"byWeekday":{"1":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"2":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"3":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"4":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"5":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"6":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}},"7":{"byHand":false,"lock":{"minutes":1380},"unlock":{"minutes":420}}}}}}"#,
    "setup.json": #"{"schema":1,"value":{"answered":true,"finished":true,"justTheLock":false,"keepsUp":["losesTrack"],"owesThePlan":false,"page":"setup-plan","sawApps":true,"sentLocks":false,"sentWeekend":false,"sleepsInDay":false,"week":{"asleep":{"minutes":1410},"awake":{"minutes":420}}}}"#,
  ],
]

extension SimPhone {
  /// An iPhone holding those files, with one of them damaged.
  static func owner(_ name: String, damaged: String? = nil) throws
    -> SimPhone
  {
    let iPhone = SimPhone()
    for (file, held) in ownerFiles[name] ?? [:] {
      let data = Data((file == damaged ? "{" : held).utf8)
      if file.hasPrefix("lockdisk~") {
        let key = file.dropFirst("lockdisk~".count).replacingOccurrences(of: "~", with: "/")
        iPhone.set { $0.files[key] = data }
      } else {
        try data.write(to: iPhone.folder.appendingPathComponent(file))
      }
    }
    return iPhone
  }
}
