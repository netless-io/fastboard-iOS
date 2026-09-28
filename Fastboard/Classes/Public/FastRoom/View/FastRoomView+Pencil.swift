//
//  FastRoomView+Pencil.swift
//  Fastboard
//
//  Created by 许允是 on 2022/1/15.
//

import Foundation
import Whiteboard

extension FastRoomView {
    /// Call this after webView setup
    func prepareForPencil() {
        pencilRoom = whiteboardView.room
        pencilRoom?.setDrawOnlyApplePencil(isPencilDrawOnly)
    }
}
