import XCTest
@testable import SeelWidget

@MainActor
final class SeelWidgetSDKConfigureTests: XCTestCase {

    override func tearDown() async throws {
        configureSDK(apiKey: "")
    }

    func testProviderConfigureIsConfiguredWithNoKey() {
        let provider = FakeHostProvider()
        SeelWidgetSDK.shared.configure(provider: provider)

        XCTAssertTrue(SeelWidgetSDK.shared.isConfigured)
        XCTAssertNil(SeelWidgetSDK.shared.apiKey)
        XCTAssertTrue(SeelWidgetSDK.shared.hostProvider === provider)
        XCTAssertEqual(SeelWidgetSDK.shared.environment, .production)
    }

    func testProviderConfigureKeepsTheEnvironment() {
        SeelWidgetSDK.shared.configure(provider: FakeHostProvider(), environment: .development)
        XCTAssertEqual(SeelWidgetSDK.shared.environment, .development)
    }

    func testProviderConfigureClearsAnEarlierKey() {
        configureSDK(apiKey: "sk_test")
        XCTAssertEqual(SeelWidgetSDK.shared.apiKey, "sk_test")

        SeelWidgetSDK.shared.configure(provider: FakeHostProvider())

        XCTAssertNil(SeelWidgetSDK.shared.apiKey)
        XCTAssertTrue(SeelWidgetSDK.shared.isConfigured)
    }

    func testKeyConfigureClearsAnEarlierProvider() {
        SeelWidgetSDK.shared.configure(provider: FakeHostProvider())

        configureSDK(apiKey: "sk_test")

        XCTAssertNil(SeelWidgetSDK.shared.hostProvider)
        XCTAssertEqual(SeelWidgetSDK.shared.apiKey, "sk_test")
        XCTAssertTrue(SeelWidgetSDK.shared.isConfigured)
    }

    func testEmptyKeyWithoutProviderIsNotConfigured() {
        configureSDK(apiKey: "")
        XCTAssertFalse(SeelWidgetSDK.shared.isConfigured)
    }
}
