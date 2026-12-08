import XCTest
@testable import PaddockCore

final class LANAddressWatchTests: XCTestCase {
    func testTheFirstAddressSeenIsNotNews() {
        var watch = LANAddressWatch()
        XCTAssertNil(watch.observe("192.168.1.23"))
        XCTAssertEqual(watch.lastKnown, "192.168.1.23")
        XCTAssertEqual(watch.current, "192.168.1.23")
    }

    func testTheSameAddressAgainIsNotNews() {
        var watch = LANAddressWatch()
        _ = watch.observe("192.168.1.23")
        XCTAssertNil(watch.observe("192.168.1.23"))
        XCTAssertNil(watch.observe("192.168.1.23"))
    }

    func testADifferentAddressIsNewsWithTheOldAndTheNew() {
        var watch = LANAddressWatch()
        _ = watch.observe("192.168.1.23")
        XCTAssertEqual(watch.observe("192.168.1.40"), LANAddressChange(old: "192.168.1.23", new: "192.168.1.40"))
        XCTAssertNil(watch.observe("192.168.1.40"), "announced once, not on every later check")
        XCTAssertEqual(watch.observe("10.0.0.7"), LANAddressChange(old: "192.168.1.40", new: "10.0.0.7"))
    }

    func testGoingOfflineIsNotNewsAndTheAddressIsRemembered() {
        var watch = LANAddressWatch()
        _ = watch.observe("192.168.1.23")
        XCTAssertNil(watch.observe(nil))
        XCTAssertNil(watch.observe(nil))
        XCTAssertNil(watch.current)
        XCTAssertEqual(watch.lastKnown, "192.168.1.23")
    }

    func testComingBackWithTheSameAddressIsNotNews() {
        var watch = LANAddressWatch()
        _ = watch.observe("192.168.1.23")
        _ = watch.observe(nil)
        XCTAssertNil(watch.observe("192.168.1.23"))
        XCTAssertEqual(watch.current, "192.168.1.23")
    }

    func testComingBackWithAnotherAddressIsNews() {
        var watch = LANAddressWatch()
        _ = watch.observe("192.168.1.23")
        _ = watch.observe(nil)
        XCTAssertEqual(watch.observe("192.168.1.40"), LANAddressChange(old: "192.168.1.23", new: "192.168.1.40"))
    }

    /// Launched with Wi-Fi off: the first address that turns up is the first one known, not a change.
    func testStartingOfflineTheFirstAddressIsNotNews() {
        var watch = LANAddressWatch()
        XCTAssertNil(watch.observe(nil))
        XCTAssertNil(watch.lastKnown)
        XCTAssertNil(watch.observe("192.168.1.23"))
        XCTAssertEqual(watch.observe("192.168.1.40"), LANAddressChange(old: "192.168.1.23", new: "192.168.1.40"))
    }

    func testTheNoticeNamesBothAddresses() {
        XCTAssertEqual(Messages.lanAddressChangedTitle, "This Mac's network address changed")
        XCTAssertEqual(Messages.lanAddressChanged(LANAddressChange(old: "192.168.1.23", new: "192.168.1.40")),
                       "192.168.1.23 is now 192.168.1.40. "
                           + "A phone or computer that reached this Mac at the old address needs the new one.")
    }
}
