/// One stop at a time. Whoever asks while it's still going waits for the same answer: a second
/// stop of its own would leave the first waiting for good.
@MainActor public final class OneStop {
  private var pending: Task<String, Never>?

  public init() {}

  public func stop(_ work: @escaping @MainActor () async -> String) async -> String {
    if let pending { return await pending.value }
    let mine = Task { await work() }
    pending = mine
    let heard = await mine.value
    if pending == mine { pending = nil }
    return heard
  }
}
