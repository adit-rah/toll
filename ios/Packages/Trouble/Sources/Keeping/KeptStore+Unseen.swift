import SavedFiles

/// A file nobody has been able to open yet, and someone who writes it all the same: iPhone starts the
/// app while the phone is locked. What they write is what they said on top of nothing, never the whole
/// file, however long they go on taking it for that.
extension KeptStore {
  func see(_ found: Store.Reading, in state: inout State) {
    switch found {
    case .value(let value), .part(let value, _): state.seen = .this(value)
    case .nothing, .newer, .unreadable: state.seen = .this(nil)
    // What they've seen or said before is still what they go by.
    case .shut: break
    }
  }

  /// What to save when they write `value`: that, and whatever there is that they haven't seen.
  func whole(_ value: Value, in state: inout State) -> Value {
    let was = state.seen.value ?? nil
    state.seen = .this(value)
    guard let there = state.held?.now ?? (state.known.value ?? nil), was != there else {
      return value
    }
    return added(value, since: was, to: there)
  }

  /// As soon as the file can be opened, what was said meanwhile goes on top of it.
  func open(_ state: inout State) {
    guard let held = state.held, case .unseen = held.was else { return }
    let found = store.read()
    note(found, in: &state)
    switch found {
    case .shut, .newer: return
    case .nothing, .unreadable: state.held?.was = state.known
    case .value(let there), .part(let there, _):
      state.held = .init(was: .this(there), now: added(held.now, since: nil, to: there))
    }
  }

  /// Two of them: the later opening couldn't see what the earlier one had left either.
  func putOnTop(of held: State.Held, _ said: Value?) -> State.Held {
    said.map { .init(was: held.was, now: added($0, since: nil, to: held.now)) } ?? held
  }

  private func added(_ now: Value, since was: Value?, to there: Value) -> Value {
    join.isOnlyWriter
      ? store.adding(now, since: was, to: there) : join.joined(was, now, there) ?? there
  }

  public var isUnseen: Bool {
    use(or: true) { state in
      if case .this = state.seen { return state.isHeldUnseen }
      if case .shut = store.read() { return true }
      return false
    }
  }

  public func keep(_ value: Value) -> Bool {
    use(or: false) { state in
      retry(&state)
      if (state.held?.now ?? store.read().value) == value {
        state.seen = .this(value)
        return true
      }
      return change(to: value, in: &state) == .saved
    }
  }
}

extension KeptState {
  var isHeldUnseen: Bool { if case .unseen = held?.was { true } else { false } }
}
