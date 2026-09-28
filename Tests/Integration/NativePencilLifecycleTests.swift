import XCTest
import UIKit
import Whiteboard

// Regression checks for the companion Whiteboard-iOS Pencil lifecycle patch.
// Uses the Objective-C runtime only in tests; Fastboard production code uses public APIs.
final class NativePencilLifecycleTests: XCTestCase {
    private final class GestureDelegate: NSObject, UIGestureRecognizerDelegate {}

    private func handler(gesture: UIGestureRecognizer, original: UIGestureRecognizerDelegate) -> NSObject {
        let type = NSClassFromString("ApplePencilDrawHandler") as! NSObject.Type
        let handler = type.init()
        handler.setValue(gesture, forKey: "originalGesture")
        handler.setValue(original, forKey: "originalDelegate")
        return handler
    }

    @MainActor func testReleasingOldHandlerDoesNotOverwriteSuccessor() {
        let gesture = UIGestureRecognizer()
        let original = GestureDelegate()
        let successor = GestureDelegate()
        autoreleasepool {
            let old = handler(gesture: gesture, original: original)
            gesture.delegate = old as? UIGestureRecognizerDelegate
            gesture.delegate = successor
        }
        XCTAssertTrue(gesture.delegate === successor)
    }

    @MainActor func testDisconnectDetachesHandlerEvenWhenCallerKeepsRoom() {
        let room = WhiteRoom()
        let gesture = UIGestureRecognizer()
        let original = GestureDelegate()
        weak var oldHandler: NSObject?
        autoreleasepool {
            let old = handler(gesture: gesture, original: original)
            oldHandler = old
            gesture.delegate = old as? UIGestureRecognizerDelegate
            room.setValue(old, forKey: "applePencilDrawHandler")
        }
        XCTAssertNotNil(oldHandler)
        room.disconnect(nil)
        XCTAssertNil(room.value(forKey: "applePencilDrawHandler"))
        XCTAssertNil(oldHandler)
        XCTAssertTrue(gesture.delegate === original)
        XCTAssertNotNil(room) // the disconnected room remains retained by the caller
    }
}
