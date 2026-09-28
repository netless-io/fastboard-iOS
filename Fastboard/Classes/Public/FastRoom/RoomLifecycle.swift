// Main-thread connection gate. A cancelled join must finish cleanup before rejoining.
final class RoomLifecycle {
    enum State { case idle, joining, joined, cancelling, leaving, failed, destroyed }
    private(set) var state: State = .idle
    private(set) var generation = 0

    func beginJoin() -> Bool {
        guard state == .idle else { return false }
        generation += 1
        state = .joining
        return true
    }

    func joined() -> Bool {
        if state == .joining { state = .joined; return true }
        if state == .cancelling { state = .leaving }
        return false
    }

    func joinFailed() {
        if state == .joining || state == .cancelling { state = .idle }
    }

    func beginLeave() {
        generation += 1
        if state == .joining { state = .cancelling }
        else if state == .joined { state = .leaving }
    }

    func left(success: Bool = true) {
        if state == .leaving { state = success ? .idle : .failed }
    }

    func destroy() { generation += 1; state = .destroyed }
    func fail() { if state != .destroyed { generation += 1; state = .failed } }
}

/// Clears captures before invoking user code; SDKs may emit setup failure and join failure.
final class RoomCompletion<Value> {
    private var callback: ((Value) -> Void)?
    init(_ callback: ((Value) -> Void)?) { self.callback = callback }
    func call(_ value: Value) {
        let callback = self.callback
        self.callback = nil
        callback?(value)
    }
}
