import XCTest
@testable import SeelWidget

@MainActor
final class NetworkManagerHostProviderTests: XCTestCase {

    private let manager = NetworkManager.shared

    override func setUp() async throws {
        CountingURLProtocol.reset()
        Request.protocolClasses = [CountingURLProtocol.self]
    }

    override func tearDown() async throws {
        Request.protocolClasses = nil
        manager.providerQuoteTimeout = NetworkManager.quoteTimeout
        configureSDK(apiKey: "")
    }

    func testProviderQuoteDeadlineMatchesTheKeyModeTimeout() {
        XCTAssertEqual(NetworkManager.quoteTimeout, 5.0)
    }

    private func createQuote() -> Recorder<Result<QuotesResponse, NetworkError>> {
        let recorder = Recorder<Result<QuotesResponse, NetworkError>>()
        let delivered = expectation(description: "quote delivered")
        delivered.assertForOverFulfill = false
        manager.createQuote(HostProviderFixtures.quoteRequest()) { result in
            recorder.record(result)
            delivered.fulfill()
        }
        wait(for: [delivered], timeout: 2)
        return recorder
    }

    private func letStragglersArrive() {
        let quiet = expectation(description: "nothing else should arrive")
        quiet.isInverted = true
        wait(for: [quiet], timeout: 0.4)
    }

    private func json(_ data: Data) throws -> NSDictionary {
        try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }

    func testProviderModeSendsTheQuoteRequestAndMakesNoNetworkCall() throws {
        let provider = FakeHostProvider { _, completion in
            completion(HostProviderFixtures.ok(HostProviderFixtures.quoteJSON(id: "q_provider")))
        }
        SeelWidgetSDK.shared.configure(provider: provider)
        let request = HostProviderFixtures.quoteRequest()

        let recorder = createQuote()

        XCTAssertEqual(provider.requests.count, 1)
        let sent = try XCTUnwrap(provider.requests.first)
        XCTAssertEqual(sent.operation, .quote)
        XCTAssertEqual(sent.path, "/v1/ecommerce/quotes")
        XCTAssertEqual(sent.apiVersion, Constants.version)
        let expectedBody = try XCTUnwrap(request.toDictionary())
        XCTAssertEqual(try json(sent.body), expectedBody as NSDictionary)
        XCTAssertEqual(CountingURLProtocol.requests.count, 0)
        guard case .success(let quote)? = recorder.values.first else { return XCTFail("expected success") }
        XCTAssertEqual(quote.quoteID, "q_provider")
    }

    func testKeyModeStillUsesTheNetworkWithTheKeyHeader() {
        configureSDK(apiKey: "sk_test_key")

        let recorder = createQuote()

        XCTAssertEqual(CountingURLProtocol.requests.count, 1)
        XCTAssertEqual(CountingURLProtocol.requests.first?.value(forHTTPHeaderField: "X-Seel-Api-Key"), "sk_test_key")
        guard case .success(let quote)? = recorder.values.first else { return XCTFail("expected success") }
        XCTAssertEqual(quote.quoteID, "key_mode")
    }

    func testBackgroundCompletionIsDeliveredOnTheMainThread() {
        let provider = FakeHostProvider { _, completion in
            DispatchQueue.global().async {
                completion(HostProviderFixtures.ok(HostProviderFixtures.quoteJSON(id: "q_bg")))
            }
        }
        SeelWidgetSDK.shared.configure(provider: provider)

        let recorder = createQuote()

        XCTAssertEqual(recorder.values.count, 1)
        XCTAssertTrue(recorder.allOnMainThread)
        guard case .success(let quote)? = recorder.values.first else { return XCTFail("expected success") }
        XCTAssertEqual(quote.quoteID, "q_bg")
    }

    func testEmptyBodyIsADecodingError() {
        SeelWidgetSDK.shared.configure(provider: FakeHostProvider { _, completion in
            completion(.success(SeelHostResponse(statusCode: 200, body: Data())))
        })
        XCTAssertTrue(isDecodingError(createQuote().values.first))
    }

    func testJunkBodyIsADecodingError() {
        SeelWidgetSDK.shared.configure(provider: FakeHostProvider { _, completion in
            completion(HostProviderFixtures.ok("<html>not json</html>"))
        })
        XCTAssertTrue(isDecodingError(createQuote().values.first))
    }

    func testNon2xxIsAServerErrorWithItsCode() {
        let provider = FakeHostProvider { _, completion in
            completion(.success(SeelHostResponse(statusCode: 500, body: Data(#"{"error":"boom"}"#.utf8))))
        }
        SeelWidgetSDK.shared.configure(provider: provider)

        let recorder = createQuote()

        XCTAssertEqual(serverErrorCode(recorder.values.first), 500)
        XCTAssertEqual(provider.requests.count, 1)
    }

    func testProviderFailureIsANetworkError() {
        SeelWidgetSDK.shared.configure(provider: FakeHostProvider { _, completion in
            completion(.failure(URLError(.notConnectedToInternet)))
        })

        let error = assertNetworkError(createQuote().values.first) as? URLError

        XCTAssertEqual(error?.code, .notConnectedToInternet)
    }

    func testAnsweringTwiceDeliversOnce() {
        SeelWidgetSDK.shared.configure(provider: FakeHostProvider { _, completion in
            completion(HostProviderFixtures.ok(HostProviderFixtures.quoteJSON(id: "first")))
            completion(HostProviderFixtures.ok(HostProviderFixtures.quoteJSON(id: "second")))
        })

        let recorder = createQuote()
        letStragglersArrive()

        XCTAssertEqual(recorder.values.count, 1)
        guard case .success(let quote)? = recorder.values.first else { return XCTFail("expected success") }
        XCTAssertEqual(quote.quoteID, "first")
    }
}

extension NetworkManagerHostProviderTests {

    func testUnansweredCallTimesOutAndALateAnswerIsIgnored() {
        manager.providerQuoteTimeout = 0.1
        var held: ProviderCompletion?
        let provider = FakeHostProvider { _, completion in held = completion }
        SeelWidgetSDK.shared.configure(provider: provider)

        let recorder = createQuote()

        let error = assertNetworkError(recorder.values.first) as? URLError
        XCTAssertEqual(error?.code, .timedOut)

        held?(HostProviderFixtures.ok(HostProviderFixtures.quoteJSON(id: "late")))
        letStragglersArrive()
        XCTAssertEqual(recorder.values.count, 1)
    }

    func testCompletionIsReleasedAfterTheDeadlineWhenTheProviderKeepsItsCallback() {
        manager.providerQuoteTimeout = 0.1
        var held: ProviderCompletion?
        SeelWidgetSDK.shared.configure(provider: FakeHostProvider { _, completion in held = completion })
        weak var weakToken: CompletionToken?

        let timedOut = expectation(description: "timed out")
        autoreleasepool {
            let token = CompletionToken()
            weakToken = token
            manager.createQuote(HostProviderFixtures.quoteRequest()) { _ in
                _ = token
                timedOut.fulfill()
            }
        }
        wait(for: [timedOut], timeout: 2)
        letStragglersArrive()

        XCTAssertNotNil(held)
        XCTAssertNil(weakToken)
    }

    func testAnswerBeforeTheDeadlineIsNotFollowedByATimeout() {
        manager.providerQuoteTimeout = 0.2
        SeelWidgetSDK.shared.configure(provider: FakeHostProvider { _, completion in
            completion(HostProviderFixtures.ok(HostProviderFixtures.quoteJSON(id: "in_time")))
        })

        let recorder = createQuote()
        letStragglersArrive()

        XCTAssertEqual(recorder.values.count, 1)
        guard case .success? = recorder.values.first else { return XCTFail("expected success") }
    }

    func testStaleGateThroughTheViewCancelsTheSupersededQuote() {
        var held: [ProviderCompletion] = []
        let provider = FakeHostProvider { _, completion in held.append(completion) }
        SeelWidgetSDK.shared.configure(provider: provider)

        let view = SeelWFPView(frame: .zero)
        let applied = Recorder<String>()
        view.optedIn = { _, quote in applied.record(quote?.quoteID ?? "nil") }
        let firstResult = Recorder<Result<QuotesResponse, NetworkError>>()
        let secondResult = Recorder<Result<QuotesResponse, NetworkError>>()
        let firstDone = expectation(description: "first completion")
        let secondDone = expectation(description: "second completion")

        view.createQuote(HostProviderFixtures.quoteRequest(), isSetup: true) { result in
            firstResult.record(result)
            firstDone.fulfill()
        }
        view.createQuote(HostProviderFixtures.quoteRequest(), isSetup: false) { result in
            secondResult.record(result)
            secondDone.fulfill()
        }
        XCTAssertEqual(held.count, 2)

        held[1](HostProviderFixtures.ok(HostProviderFixtures.quoteJSON(id: "second")))
        wait(for: [secondDone], timeout: 2)
        held[0](HostProviderFixtures.ok(HostProviderFixtures.quoteJSON(id: "first")))
        wait(for: [firstDone], timeout: 2)

        XCTAssertTrue(isCancelled(firstResult.values.first))
        guard case .success(let quote)? = secondResult.values.first else { return XCTFail("expected success") }
        XCTAssertEqual(quote.quoteID, "second")
        XCTAssertEqual(applied.values, ["second"])
    }
}

private final class CompletionToken: @unchecked Sendable {}
