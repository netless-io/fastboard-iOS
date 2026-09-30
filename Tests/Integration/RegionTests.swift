import XCTest
import Whiteboard
@testable import Fastboard

final class RegionTests: XCTestCase {
    func testEuropeanRegionIsUsedByRoomConfiguration() {
        let config = FastRoomConfiguration(appIdentifier: "app", roomUUID: "uuid",
                                           roomToken: "token", region: .EU, userUID: "uid")

        XCTAssertEqual(Region.EU.rawValue, 5)
        XCTAssertEqual(Region.EU.toWhiteRegion(), .EU)
        XCTAssertEqual(config.whiteSdkConfiguration.region, .EU)
    }

    func testLegacyLondonRegionKeepsItsRawValueAndMapping() {
        XCTAssertEqual(Region.GB.rawValue, 4)
        XCTAssertEqual(Region.GB.toWhiteRegion(), .GB)
    }
}
