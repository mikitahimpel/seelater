import SeeLaterOpenTabs

/// Holds a model's undo window open until the test opens the gate, and lets the test wait until
/// a bulk action has reached its window: by then the action has hidden its tabs and shown its
/// notice, so nothing depends on how fast the runner is.
actor UndoGate {
    private var isOpen = false
    private var arrivals = 0
    private var held: [CheckedContinuation<Void, Never>] = []
    private var watchers: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []

    nonisolated var wait: OpenTabsModel.UndoWait {
        { _ in await self.pass() }
    }

    func untilWaiting(_ count: Int) async {
        guard arrivals < count else {
            return
        }
        await withCheckedContinuation { watchers.append((count, $0)) }
    }

    func open() {
        isOpen = true
        let released = held
        held = []
        released.forEach { $0.resume() }
    }

    private func pass() async {
        arrivals += 1
        let reached = watchers.filter { $0.count <= arrivals }
        watchers.removeAll { $0.count <= arrivals }
        reached.forEach { $0.continuation.resume() }
        guard !isOpen else {
            return
        }
        await withCheckedContinuation { held.append($0) }
    }
}
