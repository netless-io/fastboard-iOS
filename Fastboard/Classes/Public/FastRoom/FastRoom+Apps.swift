import Whiteboard

extension FastRoom {
    /// True means focus was committed; it does not guarantee App setup/render success.
    @objc public func focusApp(_ appId: String, completionHandler: @escaping (Bool, Error?) -> Void) {
        precondition(Thread.isMainThread, "FastRoom must be used on the main thread")
        guard let room = room, lifecycle.state == .joined else {
            completionHandler(false, FastRoomError(type: .notReady)); return
        }
        let generation = lifecycle.generation
        room.focusApp(appId) { [weak self] committed in
            guard let self = self, self.room === room, self.lifecycle.generation == generation else {
                completionHandler(false, FastRoomError(type: .operationCancelled)); return
            }
            completionHandler(committed, nil)
        }
    }
}
