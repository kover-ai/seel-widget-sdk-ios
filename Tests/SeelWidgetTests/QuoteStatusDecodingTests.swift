import XCTest
@testable import SeelWidget

final class QuoteStatusDecodingTests: XCTestCase {

    private func decodeQuote(status: String) throws -> QuotesResponse {
        let json = #"{"quote_id":"q_1","type":"seel-wfp","price":1.5,"currency":"USD","status":"\#(status)"}"#
        return try JSONDecoder().decode(QuotesResponse.self, from: Data(json.utf8))
    }

    func testAcceptedDecodesAsAccepted() throws {
        XCTAssertEqual(try decodeQuote(status: "accepted").status, .accepted)
    }

    func testRejectedDecodesAsRejected() throws {
        XCTAssertEqual(try decodeQuote(status: "rejected").status, .rejected)
    }

    func testDeclinedDecodesAsRejected() throws {
        XCTAssertEqual(try decodeQuote(status: "declined").status, .rejected)
    }

    func testCoveredDecodesAsRejected() throws {
        XCTAssertEqual(try decodeQuote(status: "covered").status, .rejected)
    }

    func testUnknownStatusDecodesAsRejectedAndKeepsTheRestOfTheQuote() throws {
        let quote = try decodeQuote(status: "some_future_status")
        XCTAssertEqual(quote.status, .rejected)
        XCTAssertEqual(quote.quoteID, "q_1")
        XCTAssertEqual(quote.price, 1.5)
    }

    func testMissingOrNullStatusDecodesAsNil() throws {
        let missing = try JSONDecoder().decode(QuotesResponse.self, from: Data(#"{"quote_id":"q_1"}"#.utf8))
        XCTAssertNil(missing.status)
        let null = try JSONDecoder().decode(QuotesResponse.self, from: Data(#"{"quote_id":"q_1","status":null}"#.utf8))
        XCTAssertNil(null.status)
    }

    func testStatusEncodesBackToItsRawValue() throws {
        let data = try JSONEncoder().encode(try decodeQuote(status: "accepted"))
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        XCTAssertEqual(object?["status"] as? String, "accepted")
    }
}
