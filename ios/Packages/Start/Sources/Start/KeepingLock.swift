import Foundation
import Promises

/// The lock as the screens get it: whatever changes it is also kept for a new iPhone.
struct KeepingLock: LockPart {
  let lock: any StartingLock
  let phone: any StartingPhone
  let door: Door

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    let answer = await lock.send(command, at: now)
    // Let go meanwhile, so what would be kept is about to be deleted.
    if !door.isShut { await phone.keepSettings(of: lock) }
    return answer
  }

  func look(at now: Date) async { await lock.look(at: now) }
  func seen(_ places: [UUID: Bool], at now: Date) async { await lock.seen(places, at: now) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { lock.would(command, at: now) }
  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
  func notes() -> LockNotes { lock.notes() }
}
