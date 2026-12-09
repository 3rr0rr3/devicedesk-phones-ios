import XCTest
@testable import PhoneInventory

final class PhoneInventoryTests: XCTestCase {
    func testCurrentServerAddress() throws {
        let address = try ServerAddress.validate(" https://devicedesk.example.com:5443/ ")
        XCTAssertEqual(address.host, "devicedesk.example.com")
        XCTAssertEqual(address.port, 5443)
    }
    func testRejectsUnencryptedAndAmbiguousServerAddresses() {
        for address in ["http://devicedesk.example.com:5443", "https://user:pass@host", "https://host/path", "https://host?x=1", "https://host#test", "not a URL"] {
            XCTAssertThrowsError(try ServerAddress.validate(address), address)
        }
    }
    func testPhoneWithoutPasswordDecodesForNonAdmins() throws {
        let json = #"{"phones":[{"id":"one","firstName":"Ana","lastName":"Test","extension":"001","model":"Yealink T54W","serial":"ABC","instanceId":"123","clinic":null}]}"#
        let phone = try JSONDecoder().decode(PhoneResponse.self, from: Data(json.utf8)).phones[0]
        XCTAssertEqual(phone.person, "Ana Test")
        XCTAssertEqual(phone.extension, "001")
        XCTAssertNil(phone.password)
        XCTAssertNil(phone.clinic)
    }
    func testPhoneWithPasswordDecodesForAdmin() throws {
        let json = #"{"id":"one","firstName":"Ana","lastName":"Test","extension":"20","model":"Yealink T54W","serial":"ABC","instanceId":"123","clinic":null,"password":"test-only"}"#
        let phone = try JSONDecoder().decode(Phone.self, from: Data(json.utf8))
        XCTAssertEqual(phone.password, "test-only")
        XCTAssertEqual(PhoneOrder.ext.value(phone), "20")
    }
    func testOnlyExactAdminRoleHasPasswordAccess() {
        XCTAssertTrue(Account(email: "test@example.com", role: "Admin").isAdmin)
        for role in ["Technician", "Viewer", "admin", ""] {
            XCTAssertFalse(Account(email: "test@example.com", role: role).isAdmin)
        }
    }
    func testExtensionSortIsNumeric() {
        let extensions = ["100", "20", "3"]
        XCTAssertEqual(extensions.sorted { $0.localizedStandardCompare($1) == .orderedAscending }, ["3", "20", "100"])
    }
}
