//
//  FastRoom+Pencil.swift
//  Fastboard
//
//  Created by 许允是 on 2022/1/15.
//

import Foundation
import Whiteboard
import UIKit

extension FastRoom {
    func prepareForSystemPencilBehavior() {
        // Pencil stuff
        updateIfFollowSystemPencilBehavior(FastRoom.followSystemPencilBehavior)
        NotificationCenter.default.addObserver(self, selector: #selector(pencilFollowBehaviorDidChange), name: pencilBehaviorUpdateNotificationName, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(onDidBecomeActiveNotification), name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    
    @objc func onDidBecomeActiveNotification() {
        updateIfFollowSystemPencilBehavior(FastRoom.followSystemPencilBehavior)
    }
    
    @objc
    func pencilFollowBehaviorDidChange() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.pencilFollowBehaviorDidChange() }
            return
        }
        updateIfFollowSystemPencilBehavior(FastRoom.followSystemPencilBehavior)
    }
    
    fileprivate func updateIfFollowSystemPencilBehavior(_ follow: Bool) {
        let useSystemPreference = follow && !view.traitCollection.hasCompact
        var drawOnlyPencil = roomConfig.drawOnlyApplePencil
        if #available(iOS 14.0, *), useSystemPreference {
            drawOnlyPencil = UIPencilInteraction.prefersPencilOnlyDrawing
        }
        view.isPencilDrawOnly = drawOnlyPencil
        if #available(iOS 12.1, *) {
            if useSystemPreference {
                if !view.interactions.contains(where: { $0 is UIPencilInteraction }) {
                    let pencil = UIPencilInteraction()
                    pencil.delegate = self
                    view.addInteraction(pencil)
                }
            } else {
                if let interaction = view.interactions.compactMap({ $0 as? UIPencilInteraction }).first {
                    view.removeInteraction(interaction)
                }
            }
        }
    }
}

extension FastRoom: UIPencilInteractionDelegate {
    @available(iOS 12.1, *)
    public func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
        view.overlay?.respondTo?(pencilTap: UIPencilInteraction.preferredTapAction)
    }
}
