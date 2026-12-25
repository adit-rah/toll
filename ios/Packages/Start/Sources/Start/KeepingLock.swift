import Foundation
import Promises

/// The lock as the screens get it: whatever changes it is also kept for a new iPhone.
struct KeepingLock: LockPart {
  let lock: any StartingLock
  let phone: any StartingPhone

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    let answer = await lock.send(command, at: now)
    await phone.keepSettings(of: lock)
    return answer
  }

  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
}
