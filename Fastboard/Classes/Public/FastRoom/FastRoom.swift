//
//  Fastboard.swift
//  Fastboard
//
//  Created by xuyunshi on 2021/12/29.
//

import UIKit
import Whiteboard

let pencilBehaviorUpdateNotificationName = Notification.Name("pencilBehaviorUpdateNotificationName")

/// Representing whiteboard object.
public class FastRoom: NSObject {
    /// Change this value to indicate if pencil will follow the system preference
    /// And this variable will only effect on iPad (Which has no compact sizeClass)
    /// Default is true
    private static let pencilPreferenceLock = NSLock()
    private static var pencilPreference = true
    @objc
    public static var followSystemPencilBehavior: Bool {
        get {
            pencilPreferenceLock.lock()
            defer { pencilPreferenceLock.unlock() }
            return pencilPreference
        }
        set {
            pencilPreferenceLock.lock()
            pencilPreference = newValue
            pencilPreferenceLock.unlock()
            NotificationCenter.default.post(name: pencilBehaviorUpdateNotificationName, object: nil)
        }
    }
    
    /// The view you should add to your viewController
    @objc
    public let view: FastRoomView
    
    /// The whiteSDK object, do not update it's delegate directly
    /// using 'commonDelegate' instead
    @objc
    public var whiteSDK: WhiteSDK!
    
    /// The whiteRoom object, do not update it's delegate directly
    /// using 'roomDelegate' instead
    @objc
    public var room: WhiteRoom? {
        didSet {
            guard let room = room else {
                pendingWritableUpdate = nil
                view.pencilRoom = nil
                view.overlay?.tearDown?()
                return
            }
            view.overlay?.setupWith(room: room, fastboardView: self.view, direction: view.operationBarDirection)
            guard self.room === room, lifecycle.state == .joined else { return }
            delegate?.fastboardDidSetupOverlay?(self, overlay: view.overlay)
            guard self.room === room, lifecycle.state == .joined else { return }
            initStateAfterJoinRoom()
            if self.room === room, lifecycle.state == .joined {
                view.prepareForPencil()
            }
        }
    }
    
    /// The delegate of fastboard
    /// Wrapped the whiteRoom and whiteSDK event
    @objc
    public weak var delegate: FastRoomDelegate?
    
    /// Observes WhiteSDK callbacks while preserving Fastboard's internal handling.
    /// Set before joinRoom() to receive the initial onApplianceInitLoadingChange events.
    /// A terminal renderer failure has loading=false, phase="ready", status="error".
    /// The proxy holds this delegate weakly; the caller must retain it.
    @objc
    public var commonDelegate: WhiteCommonCallbackDelegate? {
        get { sdkDelegateProxy.target as? WhiteCommonCallbackDelegate }
        set {
            sdkDelegateProxy.target = newValue
            // Ask WhiteSDK to deliver any cached preload result to the updated proxy target.
            whiteSDK?.setCommonCallbackDelegate(sdkDelegateProxy)
        }
    }

    /// Proxy for whiteRoom delegate
    @objc
    public var roomDelegate: WhiteRoomCallbackDelegate? {
        get { roomDelegateProxy.target as? WhiteRoomCallbackDelegate }
        set { roomDelegateProxy.target = newValue }
    }
    let roomConfig: WhiteRoomConfig
    let lifecycle = RoomLifecycle()
    private var leaveCompletions: [() -> Void] = []
    private var pendingJoin: RoomCompletion<Result<WhiteRoom, FastRoomError>>?
    private var pendingWritableUpdate: NSObject?
    
    lazy var roomDelegateProxy = WhiteRoomCallBackDelegateProxy.target(nil, middleMan: self)
    lazy var sdkDelegateProxy = WhiteCommonCallbackDelegateProxy.target(nil, middleMan: self)
    
    // MARK: - Public
    
    /// Call the method to join the whiteRoom
    @objc public func joinRoom() {
        joinRoom(completionHandler: nil)
    }
    
    @objc
    public func disconnectRoom() {
        disconnectRoom(completionHandler: nil)
    }

    /// Completes after a pending join has been cancelled and its room has left.
    public func disconnectRoom(completionHandler: (() -> Void)?) {
        precondition(Thread.isMainThread, "FastRoom must be used on the main thread")
        if lifecycle.state == .idle || lifecycle.state == .failed {
            completionHandler?()
            return
        }
        if let completion = completionHandler { leaveCompletions.append(completion) }
        lifecycle.beginLeave()
        guard let oldRoom = room else { return }
        room = nil
        view.pencilRoom = nil
        finishDisconnect(oldRoom)
    }

    private func finishDisconnect(_ oldRoom: WhiteRoom) {
        oldRoom.disconnect { [self] in
            lifecycle.left()
            completeLeave()
        }
    }

    private func completeLeave() {
        let completions = leaveCompletions
        leaveCompletions.removeAll()
        completions.forEach { $0() }
    }
    
    @objc
    public func updateWritable(_ writable: Bool, completion: ((Error?)->Void)?) {
        precondition(Thread.isMainThread, "FastRoom must be used on the main thread")
        guard let room = room, lifecycle.state == .joined else {
            completion?(FastRoomError(type: .notReady)); return
        }
        guard pendingWritableUpdate == nil else {
            completion?(FastRoomError(type: .busy)); return
        }
        let generation = lifecycle.generation
        let token = NSObject()
        pendingWritableUpdate = token
        room.setWritable(writable, completionHandler: { [weak self] actualWritable, error in
            guard let self = self else {
                completion?(FastRoomError(type: .operationCancelled)); return
            }
            if self.pendingWritableUpdate === token {
                self.pendingWritableUpdate = nil
            }
            guard self.room === room,
                  self.lifecycle.generation == generation else {
                completion?(FastRoomError(type: .operationCancelled)); return
            }
            if error == nil, actualWritable {
                room.disableSerialization(false)
                
                // Get latest color when set writable true
                if let colorNumbers = room.state.memberState?.strokeColor {
                    let color = UIColor.init(numberArray: colorNumbers)
                    self.view.overlay?.update(strokeColor: color)
                }
            }
            completion?(error)
        })
    }
    
    /// Call the method to join the whiteRoom
    public func joinRoom(completionHandler: ((Result<WhiteRoom, FastRoomError>)->Void)? = nil) {
        precondition(Thread.isMainThread, "FastRoom must be used on the main thread")
        guard lifecycle.beginJoin() else {
            completionHandler?(.failure(FastRoomError(type: .busy))); return
        }
        let completion = RoomCompletion(completionHandler)
        pendingJoin = completion
        // Keep the caller's explicit configuration; system preference is applied
        // through the public room API once joined, without mutating roomConfig.
        pencilFollowBehaviorDidChange()
        delegate?.fastboardPhaseDidUpdate(self, phase: .connecting)
        guard lifecycle.state == .joining else {
            lifecycle.joinFailed()
            completeLeave()
            completion.call(.failure(FastRoomError(type: .operationCancelled)))
            return
        }
        whiteSDK.joinRoom(with: roomConfig,
                          callbacks: roomDelegateProxy) { [weak self] success, room, error in
            guard let self = self else {
                room?.disconnect(nil)
                completion.call(.failure(FastRoomError(type: .operationCancelled)))
                return
            }
            self.handleJoinResult(success: success, room: room, error: error, completion: completion)
        }
    }

    private func handleJoinResult(success: Bool, room: WhiteRoom?, error: Error?,
                                  completion: RoomCompletion<Result<WhiteRoom, FastRoomError>>) {
            let cancelled = lifecycle.state != .joining
            guard success, error == nil, let room = room else {
                lifecycle.joinFailed()
                let fastError = cancelled ? FastRoomError(type: .operationCancelled) :
                    error.map { FastRoomError(type: .joinRoom, error: $0) } ??
                    FastRoomError(type: .joinRoom, info: ["info": "join returned no room"])
                if !cancelled { self.delegate?.fastboardDidOccurError(self, error: fastError) }
                if cancelled { completeLeave() }
                completion.call(.failure(fastError))
                return
            }
            guard lifecycle.joined() else {
                finishDisconnect(room)
                completion.call(.failure(FastRoomError(type: .operationCancelled)))
                return
            }
            room.disableSerialization(false)
            self.room = room
            guard self.room === room, lifecycle.state == .joined else {
                completion.call(.failure(FastRoomError(type: .operationCancelled))); return
            }
            completion.call(.success(room))
            if self.room === room, lifecycle.state == .joined {
                self.delegate?.fastboardDidJoinRoomSuccess(self, room: room)
            }
    }
    
    // MARK: - Private
    func initStateAfterJoinRoom() {
        guard let state = room?.state else { return }
        if let appliance = state.memberState?.currentApplianceName {
            view.overlay?.initUIWith(appliance: appliance, shape: state.memberState?.shapeType)
        } else {
            view.overlay?.initUIWith(appliance: nil, shape: nil)
        }
        
        view.overlay?.update(boxState: state.windowBoxState)
        
        if let pageState = state.pageState {
            view.overlay?.update(pageState: pageState)
        }
        
        if let strokeWidth = state.memberState?.strokeWidth?.floatValue {
            view.overlay?.update(strokeWidth: strokeWidth)
        }
        
        if let nums = state.memberState?.strokeColor {
            let color = UIColor.init(numberArray: nums)
            view.overlay?.update(strokeColor: color)
        }
    }
    
    /// Create a Fastboard with FastConfiguration
    /// - Parameter configuration: Configuration for fastboard
    @objc
    convenience init(configuration: FastRoomConfiguration) {
        func defaultOverlay() -> FastRoomOverlay {
            if UIScreen.main.traitCollection.hasCompact {
                return CompactFastRoomOverlay()
            } else {
                return RegularFastRoomOverlay()
            }
        }
        let fastboardOverlay = configuration.customOverlay ?? defaultOverlay()
        let fastboardView = FastRoomView(overlay: fastboardOverlay,
                                         enableHttpScheme: configuration.enableHttpScheme)
        self.init(view: fastboardView,
                  roomConfig: configuration.whiteRoomConfig,
                  sdkConfig: configuration.whiteSdkConfiguration)
    }
    
    init(view: FastRoomView,
         roomConfig: WhiteRoomConfig,
         sdkConfig: WhiteSdkConfiguration){
        self.view = view
        self.roomConfig = roomConfig
        super.init()
        let whiteSDK = WhiteSDK(whiteBoardView: view.whiteboardView,
                                config: sdkConfig,
                                commonCallbackDelegate: self.sdkDelegateProxy)
        self.whiteSDK = whiteSDK
        self.prepareForSystemPencilBehavior()
    }
}

extension FastRoom: WhiteCommonCallbackDelegate {
    public func logger(_ dict: [AnyHashable : Any]) {}
    
    public func throwError(_ error: Error) {}
    
    public func sdkSetupFail(_ error: Error) {
        lifecycle.fail()
        let completion = pendingJoin
        pendingJoin = nil
        completeLeave()
        completion?.call(.failure(FastRoomError(type: .setupSDK, error: error)))
        delegate?.fastboardDidOccurError(self, error: .init(type: .setupSDK, error: error))
    }
}

extension FastRoom: WhiteRoomCallbackDelegate {
    public func firePhaseChanged(_ phase: WhiteRoomPhase) {
        let leaving = lifecycle.state == .cancelling || lifecycle.state == .leaving
        guard lifecycle.state == .joining || lifecycle.state == .joined ||
                (leaving && (phase == .disconnecting || phase == .disconnected)) else { return }
        let fastPhase = FastRoomPhase(rawValue: phase.rawValue) ?? .unknown
        view.overlay?.update(roomPhase: fastPhase)
        delegate?.fastboardPhaseDidUpdate(self, phase: fastPhase)
    }
    
    public func fireRoomStateChanged(_ modifyState: WhiteRoomState!) {
        guard lifecycle.state == .joined, let modifyState = modifyState else { return }
        if let _ = modifyState.memberState {
            // SDK merges partial callbacks into room.state before notifying us.
            initStateAfterJoinRoom()
        }
        if let pageState = modifyState.pageState {
            view.overlay?.update(pageState: pageState)
        }
        if let boxState = modifyState.windowBoxState {
            view.overlay?.update(boxState: boxState)
        }
    }
    
    public func fireDisconnectWithError(_ error: String!) {
        disconnectRoom()
        delegate?.fastboardDidOccurError(self, error: .init(type: .disconnected, info: ["info": error ?? ""]))
    }
    
    public func fireKicked(withReason reason: String!) {
        disconnectRoom()
        delegate?.fastboardUserKickedOut(self, reason: reason)
    }
    
    public func fireCanUndoStepsUpdate(_ canUndoSteps: Int) {
        guard lifecycle.state == .joined || lifecycle.state == .joining else { return }
        view.overlay?.update(undoEnable: canUndoSteps > 0)
    }
    
    public func fireCanRedoStepsUpdate(_ canRedoSteps: Int) {
        guard lifecycle.state == .joined || lifecycle.state == .joining else { return }
        view.overlay?.update(redoEnable: canRedoSteps > 0)
    }
}
