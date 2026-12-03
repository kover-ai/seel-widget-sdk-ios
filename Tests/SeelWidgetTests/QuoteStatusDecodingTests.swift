import XCTest
@testable import SeelWidget

final class QuoteStatusDecodingTests: XCTestCase {

    private func decodeQuote(status: String) throws -> QuotesResponse {
        let json = #"{"quote_id":"q_1","type":"seel-wfp","price":1.5,"currency":"USD","status":"\#(status)"}"#
        return try JSONDecoder().decode(QuotesResponse.self, from: Data(json.utf8))
    }

    func testAcceptedDecodesAsAccepted() throws {
        let quote = try decodeQuote(status: "accepted")
        XCTAssertEqual(quote.status, .accepted)
        XCTAssertFalse(quote.hasUnrecognizedStatus)
    }

    func testRejectedDecodesAsRejected() throws {
        let quote = try decodeQuote(status: "rejected")
        XCTAssertEqual(quote.status, .rejected)
        XCTAssertFalse(quote.hasUnrecognizedStatus)
    }

    func testDeclinedDecodesAsUnrecognizedRejected() throws {
        let quote = try decodeQuote(status: "declined")
        XCTAssertEqual(quote.status, .rejected)
        XCTAssertTrue(quote.hasUnrecognizedStatus)
    }

    func testCoveredDecodesAsUnrecognizedRejected() throws {
        let quote = try decodeQuote(status: "covered")
        XCTAssertEqual(quote.status, .rejected)
        XCTAssertTrue(quote.hasUnrecognizedStatus)
    }

    func testUnknownStatusKeepsTheRestOfTheQuote() throws {
        let quote = try decodeQuote(status: "some_future_status")
        XCTAssertEqual(quote.status, .rejected)
        XCTAssertTrue(quote.hasUnrecognizedStatus)
        XCTAssertEqual(quote.quoteID, "q_1")
        XCTAssertEqual(quote.price, 1.5)
    }

    func testMissingOrNullStatusDecodesAsNil() throws {
        let missing = try JSONDecoder().decode(QuotesResponse.self, from: Data(#"{"quote_id":"q_1"}"#.utf8))
        XCTAssertNil(missing.status)
        XCTAssertFalse(missing.hasUnrecognizedStatus)
        let null = try JSONDecoder().decode(QuotesResponse.self, from: Data(#"{"quote_id":"q_1","status":null}"#.utf8))
        XCTAssertNil(null.status)
        XCTAssertFalse(null.hasUnrecognizedStatus)
    }

    func testStatusEncodesBackToTheServerValue() throws {
        for raw in ["accepted", "declined"] {
            let data = try JSONEncoder().encode(try decodeQuote(status: raw))
            let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            XCTAssertEqual(object?["status"] as? String, raw)
        }
    }
}
