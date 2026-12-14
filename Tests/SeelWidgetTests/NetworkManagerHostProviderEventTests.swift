import XCTest
@testable import SeelWidget

@MainActor
final class NetworkManagerHostProviderEventTests: XCTestCase {

    private let manager = NetworkManager.shared

    override func setUp() async throws {
        CountingURLProtocol.reset()
        Request.protocolClasses = [CountingURLProtocol.self]
    }

    override func tearDown() async throws {
        Request.protocolClasses = nil
        manager.providerEventTimeout = NetworkManager.eventTimeout
        manager.providerQuoteTimeout = NetworkManager.quoteTimeout
        manager.userConfigOutcomeObserver = nil
        configureSDK(apiKey: "")
    }

    private func sendEvent() -> Recorder<Result<EventsResponse, NetworkError>> {
        let recorder = Recorder<Result<EventsResponse, NetworkError>>()
        let delivered = expectation(description: "event delivered")
        delivered.assertForOverFulfill = false
        SeelWidgetSDK.shared.createEvents(HostProviderFixtures.eventsRequest()) { result in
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

    func testEventTimeoutMatchesTheKeyModeTimeout() {
        XCTAssertEqual(NetworkManager.eventTimeout, 30.0)
    }

    func testProviderModeSendsTheEventAndMakesNoNetworkCall() throws {
        let provider = FakeHostProvider { _, completion in
            completion(HostProviderFixtures.ok(HostProviderFixtures.eventsResponseJSON))
        }
        SeelWidgetSDK.shared.configure(provider: provider)

        let recorder = sendEvent()

        XCTAssertEqual(provider.requests.count, 1)
        let sent = try XCTUnwrap(provider.requests.first)
        XCTAssertEqual(sent.operation, .event)
        XCTAssertEqual(sent.path, "/v1/ecommerce/events")
        XCTAssertEqual(sent.apiVersion, Constants.version)
        let body = try json(sent.body)
        let eventID = try XCTUnwrap(body["event_id"] as? String)
        XCTAssertFalse(eventID.isEmpty)
        XCTAssertEqual(body["session_id"] as? String, "s-1")
        XCTAssertEqual(body["event_type"] as? String, "cart_add")
        XCTAssertEqual(body["event_info"] as? NSDictionary, ["sku": "boots"])
        XCTAssertEqual(CountingURLProtocol.requests.count, 0)
        guard case .success(let response)? = recorder.values.first else { return XCTFail("expected success") }
        XCTAssertEqual(response.eventID, "e-1")
        XCTAssertTrue(recorder.allOnMainThread)
    }

    func testServerErrorStatusIsMappedAfterOneSend() {
        let provider = FakeHostProvider { _, completion in
            completion(.success(SeelHostResponse(statusCode: 500, body: Data("boom".utf8))))
        }
        SeelWidgetSDK.shared.configure(provider: provider)

        let recorder = sendEvent()
        letStragglersArrive()

        XCTAssertEqual(provider.requests.count, 1)
        XCTAssertEqual(recorder.values.count, 1)
        guard case .failure(.serverError(let code))? = recorder.values.first else { return XCTFail("expected serverError") }
        XCTAssertEqual(code, 500)
    }

    func testJunkSuccessBodyIsADecodingError() {
        let provider = FakeHostProvider { _, completion in completion(HostProviderFixtures.ok("not json")) }
        SeelWidgetSDK.shared.configure(provider: provider)

        let recorder = sendEvent()

        guard case .failure(.decodingError)? = recorder.values.first else { return XCTFail("expected decodingError") }
    }

    func testProviderFailureIsANetworkError() {
        struct HostDown: Error {}
        let provider = FakeHostProvider { _, completion in completion(.failure(HostDown())) }
        SeelWidgetSDK.shared.configure(provider: provider)

        let recorder = sendEvent()

        guard case .failure(.networkError(let error))? = recorder.values.first else { return XCTFail("expected networkError") }
        XCTAssertTrue(error is HostDown)
    }

    func testUnansweredEventTimesOutAndALateAnswerIsIgnored() {
        manager.providerEventTimeout = 0.1
        var held: ProviderCompletion?
        let provider = FakeHostProvider { _, completion in held = completion }
        SeelWidgetSDK.shared.configure(provider: provider)

        let recorder = sendEvent()
        held?(HostProviderFixtures.ok(HostProviderFixtures.eventsResponseJSON))
        letStragglersArrive()

        XCTAssertEqual(recorder.values.count, 1)
        guard case .failure(.networkError(let error))? = recorder.values.first else { return XCTFail("expected networkError") }
        XCTAssertEqual((error as? URLError)?.code, .timedOut)
    }

    func testKeyModeEventStillUsesTheNetworkWithTheKeyHeader() {
        CountingURLProtocol.responseBody = Data(HostProviderFixtures.eventsResponseJSON.utf8)
        configureSDK(apiKey: "sk_test_key")

        let recorder = sendEvent()

        XCTAssertEqual(CountingURLProtocol.requests.count, 1)
        let request = CountingURLProtocol.requests.first
        XCTAssertEqual(request?.value(forHTTPHeaderField: "X-Seel-Api-Key"), "sk_test_key")
        XCTAssertEqual(request?.url?.host, "log-test.seel.com")
        XCTAssertEqual(request?.url?.path, "/v1/ecommerce/events")
        guard case .success(let response)? = recorder.values.first else { return XCTFail("expected success") }
        XCTAssertEqual(response.eventID, "e-1")
    }

    func testProviderModeUserConfigEncodesTheUserIDAndMakesNoNetworkCall() throws {
        let provider = FakeHostProvider { _, completion in completion(HostProviderFixtures.ok("{}")) }
        SeelWidgetSDK.shared.configure(provider: provider)

        manager.postUserConfig(merchantID: "m-1", userID: "user/1 a?b#c", optedOut: true)

        XCTAssertEqual(provider.requests.count, 1)
        let sent = try XCTUnwrap(provider.requests.first)
        XCTAssertEqual(sent.operation, .userConfig)
        XCTAssertEqual(sent.path, "/v1/ecommerce/user-configs/user%2F1%20a%3Fb%23c")
        XCTAssertEqual(sent.apiVersion, Constants.version)
        let expected = try XCTUnwrap(UserConfigRequest(merchantID: "m-1", optedOut: true).toDictionary())
        XCTAssertEqual(try json(sent.body), expected as NSDictionary)
        letStragglersArrive()
        XCTAssertEqual(CountingURLProtocol.requests.count, 0)
    }

    private func userConfigOutcome(answer: Result<SeelHostResponse, Error>) -> [Bool] {
        let recorder = Recorder<Bool>()
        let done = expectation(description: "user config settled")
        done.assertForOverFulfill = false
        manager.userConfigOutcomeObserver = { ok in
            recorder.record(ok)
            done.fulfill()
        }
        SeelWidgetSDK.shared.configure(provider: FakeHostProvider { _, completion in completion(answer) })
        manager.postUserConfig(merchantID: "m-1", userID: "u-1", optedOut: true)
        wait(for: [done], timeout: 2)
        letStragglersArrive()
        return recorder.values
    }

    func testUserConfigJunkSuccessBodyCountsAsSuccessLikeKeyMode() {
        XCTAssertEqual(userConfigOutcome(answer: HostProviderFixtures.ok("not json")), [true])
    }

    func testUserConfigEmpty204CountsAsSuccessLikeKeyMode() {
        XCTAssertEqual(userConfigOutcome(answer: .success(SeelHostResponse(statusCode: 204, body: Data()))), [true])
    }

    func testUserConfigServerErrorIsAFailure() {
        XCTAssertEqual(userConfigOutcome(answer: .success(SeelHostResponse(statusCode: 500, body: Data()))), [false])
    }

    func testUserConfigKeepsUnreservedCharactersLiteral() throws {
        let provider = FakeHostProvider()
        SeelWidgetSDK.shared.configure(provider: provider)

        manager.postUserConfig(merchantID: "m-1", userID: "Az09-._~", optedOut: false)

        XCTAssertEqual(provider.requests.first?.path, "/v1/ecommerce/user-configs/Az09-._~")
    }
}
