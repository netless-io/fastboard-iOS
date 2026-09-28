import XCTest
import UIKit
import Whiteboard
@testable import Fastboard

final class FastRoomSafetyTests: XCTestCase {
    private struct CrossThread<Value>: @unchecked Sendable {
        let value: Value
    }

    private final class DeferredRoom: WhiteRoom {
        var writableCompletions: [(Bool, Error?) -> Void] = []
        var imageInsert: ((String) -> Void)?

        override func setWritable(_ writable: Bool,
                                  completionHandler: ((Bool, Error?) -> Void)? = nil) {
            if let completionHandler = completionHandler {
                writableCompletions.append(completionHandler)
            }
        }

        override func insertImage(_ imageInfo: WhiteImageInformation, src: String) {
            imageInsert?(src)
        }
    }

    @MainActor
    private func ready(room: DeferredRoom = DeferredRoom()) -> (FastRoom, DeferredRoom) {
        let config = FastRoomConfiguration(appIdentifier: "test", roomUUID: "test",
                                           roomToken: "test", region: .CN, userUID: "test")
        let fast = FastRoom(configuration: config)
        room.setValue(WhiteRoomState(), forKey: "state")
        XCTAssertTrue(fast.lifecycle.beginJoin())
        XCTAssertTrue(fast.lifecycle.joined())
        fast.room = room
        return (fast, room)
    }

    @MainActor func testSupportedSdkAppliancesAlwaysBuildAnOperationItem() {
        let appliances: [WhiteApplianceNameKey] = [
            .AppliancePencilEraser, .ApplianceLaserPen,
            .ApplianceHand, .ApplianceLaserPointer,
        ]
        for appliance in appliances {
            let item = FastRoomDefaultOperationItem.selectableApplianceItem(appliance)
            XCTAssertNotNil(item.buildView(interrupter: nil))
        }
    }

    @available(iOS 13.0, *)
    @MainActor func testBackgroundImageInsertionIsMarshalledToMainThread() async {
        let inserted = expectation(description: "image inserted")
        let (fast, native) = ready()
        defer { fast.room = nil }
        native.imageInsert = { src in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(src, "https://example.com/image.png")
            inserted.fulfill()
        }
        let backgroundRoom = CrossThread(value: fast)
        DispatchQueue.global().async {
            backgroundRoom.value.insertImg(URL(string: "https://example.com/image.png")!,
                                           imageSize: CGSize(width: 10, height: 20))
        }
        await fulfillment(of: [inserted], timeout: 2)
    }

    @available(iOS 13.0, *)
    @MainActor func testBackgroundPencilPreferenceIsMarshalledToMainThread() async {
        let (fast, _) = ready()
        let updated = expectation(description: "preference queued on main")
        let original = FastRoom.followSystemPencilBehavior
        DispatchQueue.global().async {
            FastRoom.followSystemPencilBehavior = false
            DispatchQueue.main.async { updated.fulfill() }
        }
        await fulfillment(of: [updated], timeout: 2)
        XCTAssertFalse(FastRoom.followSystemPencilBehavior)
        XCTAssertFalse(fast.view.interactions.contains { $0 is UIPencilInteraction })
        FastRoom.followSystemPencilBehavior = original
        fast.room = nil
    }

    @MainActor func testWritableUpdateRejectsOverlapAndAllowsRetryAfterCompletion() {
        let (fast, native) = ready()
        defer { fast.room = nil }
        var firstCompleted = false
        fast.updateWritable(true) { error in
            XCTAssertNil(error)
            firstCompleted = true
        }
        var overlapError: NSError?
        fast.updateWritable(false) { overlapError = $0 as NSError? }
        XCTAssertEqual(overlapError?.code, FastRoomErrorType.busy.rawValue)
        XCTAssertEqual(native.writableCompletions.count, 1)
        native.writableCompletions.removeFirst()(false, nil)
        XCTAssertTrue(firstCompleted)
        fast.updateWritable(false, completion: nil)
        XCTAssertEqual(native.writableCompletions.count, 1)
    }

    @MainActor func testOldWritableCallbackCannotClearNewRoomOperation() {
        let (fast, oldRoom) = ready()
        fast.updateWritable(true, completion: nil)
        let oldCompletion = oldRoom.writableCompletions.removeFirst()

        let newRoom = DeferredRoom()
        newRoom.setValue(WhiteRoomState(), forKey: "state")
        fast.room = nil
        fast.room = newRoom
        fast.updateWritable(true, completion: nil)
        oldCompletion(false, nil)

        var overlapError: NSError?
        fast.updateWritable(false) { overlapError = $0 as NSError? }
        XCTAssertEqual(overlapError?.code, FastRoomErrorType.busy.rawValue)
        XCTAssertEqual(newRoom.writableCompletions.count, 1)
        newRoom.writableCompletions.removeFirst()(false, nil)
        fast.room = nil
    }
}
