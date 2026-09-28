import Whiteboard

extension FastRoom {
    /// Preserves accepted/reason/message from Whiteboard. Lifecycle errors are separate.
    public func dispatchDocsEvent(_ event: WhiteWindowDocsEventKey,
                                  options: WhiteWindowDocsEventOptions? = nil,
                                  completionHandler: @escaping (Result<WhiteDispatchDocsEventResult, Error>) -> Void) {
        precondition(Thread.isMainThread, "FastRoom must be used on the main thread")
        guard let room = room, lifecycle.state == .joined else {
            completionHandler(.failure(FastRoomError(type: .notReady))); return
        }
        let generation = lifecycle.generation
        room.dispatchDocsEvent(event, options: options) { [weak self] result in
            guard let self = self, self.room === room, self.lifecycle.generation == generation else {
                completionHandler(.failure(FastRoomError(type: .operationCancelled))); return
            }
            completionHandler(.success(result))
        }
    }

    /// Main whiteboard and document page state; does not change main-page toolbar behavior.
    /// During page transitions the SDK may report an unconfirmed state error.
    /// Wait for a unified page success event or retry with a deadline; accepted is not render-ready.
    @objc public func getPageState(_ options: WhiteWindowPageStateOptions? = nil,
                                   completionHandler: @escaping (WhiteUnifiedPageState?, Error?) -> Void) {
        precondition(Thread.isMainThread, "FastRoom must be used on the main thread")
        guard let room = room, lifecycle.state == .joined else {
            completionHandler(nil, FastRoomError(type: .notReady)); return
        }
        let generation = lifecycle.generation
        room.getPageState(options) { [weak self] state, error in
            guard let self = self, self.room === room, self.lifecycle.generation == generation else {
                completionHandler(nil, FastRoomError(type: .operationCancelled)); return
            }
            completionHandler(state, error)
        }
    }

    @objc public func querySlidePageState(_ appId: String? = nil,
                                          completionHandler: @escaping (WhiteSlidePageState?, Error?) -> Void) {
        precondition(Thread.isMainThread, "FastRoom must be used on the main thread")
        guard let room = room, lifecycle.state == .joined else {
            completionHandler(nil, FastRoomError(type: .notReady)); return
        }
        let generation = lifecycle.generation
        room.querySlidePageState(appId) { [weak self] state, error in
            guard let self = self, self.room === room, self.lifecycle.generation == generation else {
                completionHandler(nil, FastRoomError(type: .operationCancelled)); return
            }
            completionHandler(state, error)
        }
    }

    @objc public func setSlideDelegate(_ delegate: WhiteSlideDelegate?) {
        whiteSDK.setSlideDelegate(delegate)
    }
}
