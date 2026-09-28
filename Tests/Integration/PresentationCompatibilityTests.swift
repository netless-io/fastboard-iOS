import XCTest
import Whiteboard
@testable import Fastboard

final class PresentationCompatibilityTests: XCTestCase {
    @MainActor func testLatestWindowAndSlideOptionsKeepNativeWireNames() {
        let config = FastRoomConfiguration(appIdentifier: "test", roomUUID: "test", roomToken: "test", region: .CN, userUID: "test")
        let window = config.whiteRoomConfig.windowParams!
        window.forceMaximized = true
        window.lazySetupInMaximizedMode = true
        window.maxCachedAppsInMaximizedMode = 2
        let wire = window.jsonDict()
        XCTAssertEqual(wire["forceMaximized"] as? Bool, true)
        XCTAssertEqual(wire["lazySetupInMaximizedMode"] as? Bool, true)
        XCTAssertEqual(wire["maxCachedAppsInMaximizedMode"] as? Int, 2)
        let slide = WhiteSlideAppParams()
        slide.navigationButtonMode = .step
        XCTAssertEqual(slide.jsonDict()["navigationButtonMode"] as? String, "step")
    }
    private final class RecordingRoom: WhiteRoom {
        var apps: [WhiteAppParam] = []
        var pending: ((String?) -> Void)?
        var pendingFocus: ((Bool) -> Void)?
        override func addApp(_ appParams: WhiteAppParam, completionHandler: ((String?) -> Void)? = nil) {
            apps.append(appParams)
            pending = completionHandler
        }
        override func focusApp(_ appId: String, completionHandler: ((Bool) -> Void)? = nil) {
            pendingFocus = completionHandler
        }
    }

    private func ready() -> (FastRoom, RecordingRoom) {
        let config = FastRoomConfiguration(appIdentifier: "test", roomUUID: "test", roomToken: "test", region: .CN, userUID: "test")
        let fast = FastRoom(configuration: config)
        let native = RecordingRoom()
        native.setValue(WhiteRoomState(), forKey: "state")
        XCTAssertTrue(fast.lifecycle.beginJoin())
        XCTAssertTrue(fast.lifecycle.joined())
        fast.room = native
        return (fast, native)
    }

    private var pages: [WhitePptPage] {
        [WhitePptPage(src: "https://example.com/1.png", preview: "https://example.com/thumb.png", size: CGSize(width: 1280, height: 720)),
         WhitePptPage(src: "https://example.com/2.png", size: CGSize(width: 720, height: 1280))]
    }

    @MainActor func testPresentationSerializesNativeOptionsAndAttributes() throws {
        let (fast, native) = ready()
        defer { fast.room = nil }
        fast.insertPresentation(pages, title: "课件", originSize: WhiteWindowOriginSize(width: 1280, height: 720))
        let app = try XCTUnwrap(native.apps.last)
        // Same three arguments used by the native SDK's room.addApp bridge call.
        let data = try JSONSerialization.data(withJSONObject: [app.kind, app.options.jsonDict(), app.resolvedAttrs()])
        let wire = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [Any])
        XCTAssertEqual(wire[0] as? String, "Presentation")
        let options = try XCTUnwrap(wire[1] as? [String: Any])
        XCTAssertEqual(options["title"] as? String, "课件")
        XCTAssertTrue((options["scenePath"] as? String)?.hasPrefix("/") == true)
        let scenes = try XCTUnwrap(options["scenes"] as? [[String: Any]])
        XCTAssertEqual(scenes.compactMap { $0["name"] as? String }, ["1", "2"])
        let ppt = try XCTUnwrap(scenes[0]["ppt"] as? [String: Any])
        XCTAssertEqual(ppt["src"] as? String, pages[0].src)
        XCTAssertEqual(ppt["previewURL"] as? String, pages[0].previewURL)
        XCTAssertEqual(ppt["width"] as? Double, 1280)
        XCTAssertEqual(ppt["height"] as? Double, 720)
        let attrs = try XCTUnwrap(wire[2] as? [String: Any])
        XCTAssertEqual(attrs["originSize"] as? [String: Double], ["width": 1280, "height": 720])
        XCTAssertNil(options["originSize"])
    }

    @MainActor func testLegacyEntrypointsKeepKindsAndUniqueScenePaths() {
        let (fast, native) = ready()
        defer { fast.room = nil }
        fast.insertStaticDocument(pages, title: "legacy")
        fast.insertPptx(pages, title: "dynamic")
        fast.insertPptx(uuid: "task", url: "https://example.com/task", title: "dynamic task")
        fast.insertPresentation(pages, title: "new")
        fast.insertPresentation(pages, title: "new again")
        XCTAssertEqual(native.apps.map(\.kind), ["DocsViewer", "Slide", "Slide", "Presentation", "Presentation"])
        XCTAssertEqual(Set(native.apps.compactMap { $0.options.scenePath }).count, 5)
        XCTAssertTrue(native.apps.last!.resolvedAttrs().isEmpty)
    }

    @MainActor func testAppIdAndNativeNilArePreserved() {
        let (fast, native) = ready()
        defer { fast.room = nil }
        var received: [String?] = []
        fast.insertPresentation(pages, title: "ok") { received.append($0) }
        native.pending?("native-app-id")
        fast.insertPresentation(pages, title: "failure") { received.append($0) }
        native.pending?(nil)
        XCTAssertEqual(received.count, 2)
        XCTAssertEqual(received[0], "native-app-id")
        XCTAssertNil(received[1])
    }

    @MainActor func testFocusPreservesCommitAndRejectsStaleResult() {
        let (fast, native) = ready()
        defer { fast.room = nil }
        var commits: [Bool] = []
        var errors: [Error?] = []
        fast.focusApp("app") { commits.append($0); errors.append($1) }
        native.pendingFocus?(false)
        fast.focusApp("app") { commits.append($0); errors.append($1) }
        native.pendingFocus?(true)
        fast.focusApp("app") { commits.append($0); errors.append($1) }
        fast.room = nil
        native.pendingFocus?(true)
        XCTAssertEqual(commits, [false, true, false])
        XCTAssertNil(errors[0])
        XCTAssertNil(errors[1])
        XCTAssertEqual((errors[2] as NSError?)?.code, FastRoomErrorType.operationCancelled.rawValue)
    }

    @MainActor func testLateResultCannotSucceedInNewSession() {
        let (fast, native) = ready()
        defer { fast.room = nil }
        var received: [String?] = []
        fast.insertPresentation(pages, title: "pending") { received.append($0) }
        fast.lifecycle.beginLeave()
        fast.lifecycle.left()
        XCTAssertTrue(fast.lifecycle.beginJoin())
        XCTAssertTrue(fast.lifecycle.joined())
        native.pending?("old-app-id")
        XCTAssertEqual(received.count, 1)
        XCTAssertNil(received[0])
    }

    @MainActor func testInvalidStaticPagesDoNotReachSdk() {
        let (fast, native) = ready()
        defer { fast.room = nil }
        let invalid: [[WhitePptPage]] = [[], [WhitePptPage()],
            [WhitePptPage(src: "ppt://dynamic", size: CGSize(width: 1, height: 1))],
            [WhitePptPage(src: " ", size: CGSize(width: 1, height: 1))],
            [WhitePptPage(src: "https://example.com/1.png", size: CGSize(width: CGFloat.nan, height: 1))]]
        var callbacks = 0
        for pages in invalid {
            fast.insertPresentation(pages, title: "bad") { XCTAssertNil($0); callbacks += 1 }
        }
        fast.insertPresentation(pages, title: "bad size", originSize: WhiteWindowOriginSize(width: 0, height: 1)) {
            XCTAssertNil($0); callbacks += 1
        }
        XCTAssertEqual(callbacks, 6)
        XCTAssertTrue(native.apps.isEmpty)
    }
}
