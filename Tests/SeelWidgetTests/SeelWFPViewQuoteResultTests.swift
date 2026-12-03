import XCTest
@testable import SeelWidget

@MainActor
final class SeelWFPViewQuoteResultTests: XCTestCase {

    private func quote(status: String) throws -> QuotesResponse {
        let json = #"{"quote_id":"q_1","type":"seel-wfp","price":1.5,"currency":"USD","status":"\#(status)"}"#
        return try JSONDecoder().decode(QuotesResponse.self, from: Data(json.utf8))
    }

    private func lastOptedIn(after result: Result<QuotesResponse, NetworkError>) -> (Bool, QuotesResponse?)? {
        let view = SeelWFPView(frame: .zero)
        var last: (Bool, QuotesResponse?)?
        view.optedIn = { optedIn, quote in last = (optedIn, quote) }
        view.applyQuoteResult(result)
        return last
    }

    func testUnrecognizedStatusHidesTheWidgetLikeAFailedQuote() throws {
        for raw in ["declined", "covered", "some_future_status"] {
            let last = lastOptedIn(after: .success(try quote(status: raw)))
            XCTAssertEqual(last?.0, false, raw)
            XCTAssertNil(last?.1, raw)
        }
    }

    func testRejectedStatusKeepsTheQuoteButCannotOptIn() throws {
        let last = lastOptedIn(after: .success(try quote(status: "rejected")))
        XCTAssertEqual(last?.0, false)
        XCTAssertEqual(last?.1?.quoteID, "q_1")
    }
}
