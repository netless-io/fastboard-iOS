import XCTest
import UIKit
import Whiteboard
@testable import Fastboard

final class OverlayLifecycleTests: XCTestCase {
    // SDK-shaped room state with no server access; exercises real FastRoom and UIKit overlays.
    private func makeRoom() -> WhiteRoom {
        let room = WhiteRoom()
        let state = WhiteRoomState()
        let member = WhiteMemberState()
        member.currentApplianceName = .AppliancePencil
        member.strokeWidth = 4
        member.strokeColor = [255, 0, 0]
        state.setValue(member, forKey: "memberState")
        room.setValue(state, forKey: "state")
        return room
    }

    private func configuration(overlay: FastRoomOverlay) -> FastRoomConfiguration {
        let config = FastRoomConfiguration(appIdentifier: "test", roomUUID: "test", roomToken: "test", region: .CN, userUID: "test")
        config.customOverlay = overlay
        return config
    }

    @MainActor func testMemberDeltaPreservesExplicitlyHiddenPanels() {
        for overlay: FastRoomOverlay in [CompactFastRoomOverlay(), RegularFastRoomOverlay()] {
            let fastRoom = FastRoom(configuration: configuration(overlay: overlay))
            XCTAssertTrue(fastRoom.lifecycle.beginJoin())
            XCTAssertTrue(fastRoom.lifecycle.joined())
            fastRoom.room = makeRoom()
            fastRoom.setAllPanel(hide: true)
            let delta = WhiteRoomState()
            delta.setValue(WhiteMemberState(), forKey: "memberState")
            for tool: WhiteApplianceNameKey in [.AppliancePencil, .ApplianceSelector, .ApplianceEraser] {
                let member = WhiteMemberState()
                member.currentApplianceName = tool
                fastRoom.room?.state.setValue(member, forKey: "memberState")
                fastRoom.fireRoomStateChanged(delta)
                let bars = fastRoom.view.subviews.compactMap { $0 as? FastRoomControlBar }
                XCTAssertFalse(bars.isEmpty)
                XCTAssertTrue(bars.allSatisfy(\.isHidden))
            }
            fastRoom.setAllPanel(hide: false)
            XCTAssertTrue(fastRoom.view.subviews.compactMap { $0 as? FastRoomControlBar }.contains { !$0.isHidden })
            fastRoom.room = nil
        }
    }

    @MainActor func testRepeatedSetupAndLeaveReleaseControlsConstraintsAndRoom() {
        for overlay: FastRoomOverlay in [CompactFastRoomOverlay(), RegularFastRoomOverlay()] {
            let fastRoom = FastRoom(configuration: configuration(overlay: overlay))
            var expectedBars: Int?
            var expectedConstraints: Int?
            for _ in 0..<20 {
                XCTAssertTrue(fastRoom.lifecycle.beginJoin())
                XCTAssertTrue(fastRoom.lifecycle.joined())
                weak var oldRoom: WhiteRoom?
                autoreleasepool {
                    let room = makeRoom()
                    oldRoom = room
                    fastRoom.room = room
                    let bars = fastRoom.view.subviews.compactMap { $0 as? FastRoomControlBar }.count
                    let constraints = fastRoom.view.constraints.count
                    if expectedBars == nil { expectedBars = bars; expectedConstraints = constraints }
                    XCTAssertEqual(bars, expectedBars)
                    XCTAssertEqual(constraints, expectedConstraints)
                    // Direct setup must also be idempotent, even without an intervening leave.
                    overlay.setupWith(room: room, fastboardView: fastRoom.view, direction: .right)
                    XCTAssertEqual(fastRoom.view.subviews.compactMap { $0 as? FastRoomControlBar }.count, expectedBars)
                    XCTAssertEqual(fastRoom.view.constraints.count, expectedConstraints)
                    fastRoom.lifecycle.beginLeave()
                    fastRoom.room = nil
                    fastRoom.lifecycle.left()
                }
                XCTAssertNil(oldRoom)
                XCTAssertFalse(fastRoom.view.subviews.contains { $0 is FastRoomControlBar })
                XCTAssertEqual((overlay as? CompactFastRoomOverlay)?.allConstraints.count ?? (overlay as! RegularFastRoomOverlay).allConstraints.count, 0)
            }
        }
    }

    @MainActor func testExplicitPencilConfigSurvivesSystemPolicyChanges() {
        let old = FastRoom.followSystemPencilBehavior
        defer { FastRoom.followSystemPencilBehavior = old }
        FastRoom.followSystemPencilBehavior = false
        let config = configuration(overlay: CompactFastRoomOverlay())
        config.whiteRoomConfig.drawOnlyApplePencil = true
        let fastRoom = FastRoom(configuration: config)
        XCTAssertTrue(fastRoom.view.isPencilDrawOnly)
        fastRoom.pencilFollowBehaviorDidChange()
        XCTAssertTrue(config.whiteRoomConfig.drawOnlyApplePencil)
        XCTAssertTrue(fastRoom.view.isPencilDrawOnly)
        FastRoom.followSystemPencilBehavior = true
        XCTAssertTrue(config.whiteRoomConfig.drawOnlyApplePencil)
        FastRoom.followSystemPencilBehavior = false
        XCTAssertTrue(fastRoom.view.isPencilDrawOnly)
        config.whiteRoomConfig.drawOnlyApplePencil = false
        fastRoom.pencilFollowBehaviorDidChange()
        XCTAssertFalse(fastRoom.view.isPencilDrawOnly)
    }

    @MainActor func testClickStopsWhenCustomerTearsDownOverlay() {
        let overlay = RegularFastRoomOverlay()
        let view = FastRoomView(overlay: overlay)
        let room = makeRoom()
        overlay.setupWith(room: room, fastboardView: view, direction: .left)
        let sub = overlay.operationPanel.items.compactMap { $0 as? SubOpsItem }.first!
        var actions = 0
        sub.selectedApplianceItem?.action = { _, _ in actions += 1 }
        sub.interrupter = { _ in overlay.tearDown() }
        let button = sub.associatedView as! UIButton
        sub.onClick(button)
        XCTAssertEqual(actions, 0)
        XCTAssertNil(sub.room)
        XCTAssertNil(sub.subPanelView.superview)
        XCTAssertFalse(view.subviews.contains { $0 is FastRoomControlBar })
    }

    @MainActor func testRegularShapeToolsAreIsolatedBetweenRooms() {
        let first = RegularFastRoomOverlay()
        let second = RegularFastRoomOverlay()
        let firstView = FastRoomView(overlay: first)
        let secondView = FastRoomView(overlay: second)
        let firstRoom = makeRoom()
        let secondRoom = makeRoom()
        first.setupWith(room: firstRoom, fastboardView: firstView, direction: .left)
        second.setupWith(room: secondRoom, fastboardView: secondView, direction: .left)
        defer { first.tearDown(); second.tearDown() }

        func rectangle(in overlay: RegularFastRoomOverlay) -> ApplianceItem {
            let identifier = identifierFor(appliance: .ApplianceRectangle, shape: nil)
            return overlay.operationPanel.items.compactMap { $0 as? SubOpsItem }
                .flatMap(\.subOps).compactMap { $0 as? ApplianceItem }
                .first { $0.identifier == identifier }!
        }
        let firstItem = rectangle(in: first)
        let secondItem = rectangle(in: second)
        XCTAssertFalse(firstItem === secondItem)
        XCTAssertFalse(firstItem.button === secondItem.button)
        guard firstItem !== secondItem else { return }
        XCTAssertTrue(firstItem.room === firstRoom)
        XCTAssertTrue(secondItem.room === secondRoom)
        first.tearDown()
        XCTAssertTrue(secondItem.room === secondRoom)
        var clicks = 0
        secondItem.action = { room, _ in
            XCTAssertTrue(room === secondRoom)
            clicks += 1
        }
        secondItem.onClick(secondItem.button)
        XCTAssertEqual(clicks, 1)
    }

    @MainActor func testShapeTemplateCustomizationIsPreservedWithoutBindingTemplate() {
        let original = RegularFastRoomOverlay.shapeItems
        defer { RegularFastRoomOverlay.shapeItems = original }
        let template = FastRoomDefaultOperationItem.selectableApplianceItem(.ApplianceRectangle) as! ApplianceItem
        template.identifier = "custom-rectangle"
        template.setEnable(false)
        var clicks = 0
        template.action = { _, _ in clicks += 1 }
        RegularFastRoomOverlay.shapeItems = [template]
        let overlay = RegularFastRoomOverlay()
        let view = FastRoomView(overlay: overlay)
        let room = makeRoom()
        overlay.setupWith(room: room, fastboardView: view, direction: .left)
        defer { overlay.tearDown() }
        let copy = overlay.operationPanel.items.compactMap { $0 as? SubOpsItem }
            .flatMap(\.subOps).compactMap { $0 as? ApplianceItem }
            .first { $0.identifier == "custom-rectangle" }!
        XCTAssertFalse(copy === template)
        XCTAssertNil(template.room)
        XCTAssertFalse(copy.button.isEnabled)
        copy.setEnable(true)
        copy.onClick(copy.button)
        XCTAssertEqual(clicks, 1)
        XCTAssertFalse(template.button.isEnabled)
    }
}
