import XCTest
@testable import SeelWidget

typealias ProviderCompletion = @Sendable (Result<SeelHostResponse, Error>) -> Void

@MainActor
final class FakeHostProvider: SeelHostProvider {
    private(set) var requests: [SeelHostRequest] = []
    var onSend: (SeelHostRequest, @escaping ProviderCompletion) -> Void

    init(onSend: @escaping (SeelHostRequest, @escaping ProviderCompletion) -> Void = { _, _ in }) {
        self.onSend = onSend
    }

    func send(_ request: SeelHostRequest, completion: @escaping ProviderCompletion) {
        requests.append(request)
        onSend(request, completion)
    }
}

final class Recorder<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var storedValues: [Value] = []
    private var storedMainThreadFlags: [Bool] = []

    func record(_ value: Value) {
        lock.lock()
        storedValues.append(value)
        storedMainThreadFlags.append(Thread.isMainThread)
        lock.unlock()
    }

    var values: [Value] {
        lock.lock(); defer { lock.unlock() }
        return storedValues
    }

    var allOnMainThread: Bool {
        lock.lock(); defer { lock.unlock() }
        return storedMainThreadFlags.allSatisfy { $0 }
    }
}

final class CountingURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private static var storedRequests: [URLRequest] = []
    private static var storedResponseBody: Data?

    static var requests: [URLRequest] {
        lock.lock(); defer { lock.unlock() }
        return storedRequests
    }

    static var responseBody: Data? {
        get { lock.lock(); defer { lock.unlock() }; return storedResponseBody }
        set { lock.lock(); storedResponseBody = newValue; lock.unlock() }
    }

    static func reset() {
        lock.lock()
        storedRequests = []
        storedResponseBody = nil
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        CountingURLProtocol.lock.lock()
        CountingURLProtocol.storedRequests.append(request)
        CountingURLProtocol.lock.unlock()

        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: CountingURLProtocol.responseBody ?? Data(HostProviderFixtures.quoteJSON(id: "key_mode").utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

enum HostProviderFixtures {
    static func quoteJSON(id: String, status: String = "accepted") -> String {
        #"{"quote_id":"\#(id)","type":"seel-wfp","price":1.5,"currency":"USD","status":"\#(status)"}"#
    }

    static let eventsResponseJSON = #"{"event_id":"e-1","session_id":"s-1","customer_id":"c-1","event_source":"app","event_type":"cart_add"}"#

    static func eventsRequest() -> EventsRequest {
        EventsRequest(
            sessionID: "s-1",
            eventTs: "1700000000000",
            customerID: "c-1",
            deviceID: "d-1",
            eventSource: "app",
            eventType: "cart_add",
            eventInfo: ["sku": AnyCodable("boots")]
        )
    }

    static func quoteRequest() -> QuotesRequest {
        QuotesRequest(
            sessionID: "session-1",
            deviceCategory: "mobile",
            devicePlatform: "iOS",
            type: "seel-wfp",
            isDefaultOn: true,
            lineItems: [
                QuoteLineItem(
                    lineItemID: "li-1",
                    productID: "p-1",
                    productTitle: "Boots",
                    quantity: 2,
                    price: 10.5,
                    allocatedDiscounts: 0,
                    salesTax: 0.5,
                    finalPrice: 21,
                    currency: "USD",
                    requiresShipping: true,
                    category1: "Shoes",
                    category2: "Boots",
                    isFinalSale: false,
                    condition: "new",
                    extraInfo: ["gift": AnyCodable(true)]
                )
            ],
            shippingAddress: QuoteShippingAddress(address1: "1 Main St", city: "Austin", state: "TX", zipcode: "78701", country: "US"),
            customer: QuoteCustomer(customerID: "c-1", email: "a@b.com"),
            merchantID: "m-1"
        )
    }

    static func ok(_ json: String) -> Result<SeelHostResponse, Error> {
        .success(SeelHostResponse(statusCode: 200, body: Data(json.utf8)))
    }
}

@discardableResult
func assertNetworkError(_ result: Result<QuotesResponse, NetworkError>?, file: StaticString = #filePath, line: UInt = #line) -> Error? {
    guard case .failure(.networkError(let error))? = result else {
        XCTFail("expected .networkError, got \(String(describing: result))", file: file, line: line)
        return nil
    }
    return error
}

func isDecodingError(_ result: Result<QuotesResponse, NetworkError>?) -> Bool {
    if case .failure(.decodingError)? = result { return true }
    return false
}

func serverErrorCode(_ result: Result<QuotesResponse, NetworkError>?) -> Int? {
    if case .failure(.serverError(let code))? = result { return code }
    return nil
}

func isCancelled(_ result: Result<QuotesResponse, NetworkError>?) -> Bool {
    if case .failure(.cancelled)? = result { return true }
    return false
}

// The one place tests call the deprecated key configure, so its warning appears once.
@MainActor
func configureSDK(apiKey: String, environment: SeelEnvironment = .development) {
    SeelWidgetSDK.shared.configure(apiKey: apiKey, environment: environment)
}
