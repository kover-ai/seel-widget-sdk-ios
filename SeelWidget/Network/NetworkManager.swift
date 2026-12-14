import Foundation

/// Network manager responsible for encapsulating all network requests
@MainActor
class NetworkManager {
    
    // MARK: - Singleton
    public static let shared = NetworkManager()
    
    // MARK: - Private Properties
    private let seelWidgetSDK: SeelWidgetSDK

    // Shared so provider mode cannot drift from the key-mode quote timeout.
    static let quoteTimeout: TimeInterval = 5.0
    // A var so tests can use a short deadline.
    var providerQuoteTimeout: TimeInterval = NetworkManager.quoteTimeout
    // Events and user configs: 30 s is the key-mode default RequestConfiguration timeout.
    static let eventTimeout: TimeInterval = 30.0
    var providerEventTimeout: TimeInterval = NetworkManager.eventTimeout
    // Fire-and-forget calls have no completion, so tests observe the provider-mode user-config outcome here.
    var userConfigOutcomeObserver: (@MainActor @Sendable (Bool) -> Void)?
    
    // MARK: - Initialization
    private init() {
        self.seelWidgetSDK = SeelWidgetSDK.shared
    }
    
    // MARK: - Public Properties
    
    /// Get base URL
    private var baseURL: String {
        switch seelWidgetSDK.environment {
        case .development:
            return "https://api-test.seel.com"
        case .production:
            return "https://api.seel.com"
        }
    }

    /// Events endpoint base URL
    private var logBaseURL: String {
        switch seelWidgetSDK.environment {
        case .development:
            return "https://log-test.seel.com"
        case .production:
            return "https://log.seel.com"
        }
    }
    
    // MARK: - Private Methods
    
    /// Build complete URL
    private func buildURL(endpoint: String, base customBaseURL: String? = nil) -> String {
        let base = customBaseURL ?? baseURL
        let cleanEndpoint = endpoint.hasPrefix("/") ? String(endpoint.dropFirst()) : endpoint
        return "\(base)/\(cleanEndpoint)"
    }
    
    /// Create default request configuration
    private func createDefaultConfiguration() throws -> RequestConfiguration {
        guard let apiKey = seelWidgetSDK.apiKey, !apiKey.isEmpty else {
            throw NetworkError.networkError(NSError(domain: "NetworkManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "API Key is required but not configured"]))
        }
        
        return RequestConfiguration(
            headers: [
                "Content-Type": "application/json",
                "Accept": "application/json",
                "X-Seel-Api-Version": Constants.version,
                "X-Seel-Api-Key": apiKey,
            ]
        )
    }
    
    // MARK: - Public Methods
    
    /// Generic POST request
    /// - Parameters:
    ///   - endpoint: API endpoint
    ///   - requestBody: Request body (Codable object)
    ///   - responseType: Response type
    ///   - completion: Completion callback
    public func post<T: Codable, R: Codable & Sendable>(
        baseURL: String? = nil,
        timeoutInterval: TimeInterval? = nil,
        endpoint: String,
        requestBody: T,
        responseType: R.Type,
        completion: @escaping @Sendable (Result<R, NetworkError>) -> Void
    ) {
        do {
            var configuration = try createDefaultConfiguration()
            if let timeoutInterval = timeoutInterval {
                configuration.timeoutInterval = timeoutInterval
            }
            let request = Request(configuration: configuration)
            
            // Convert Codable object to dictionary
            let parameters: [String: Any]
            if let dict = requestBody.toDictionary() {
                parameters = dict
            } else {
                completion(.failure(.networkError(NSError(domain: "NetworkManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to convert request body to dictionary"]))))
                return
            }
            
            request.post(
                url: buildURL(endpoint: endpoint, base: baseURL),
                parameters: parameters,
                responseType: responseType,
                completion: completion
            )
        } catch {
            completion(.failure(error as? NetworkError ?? .networkError(error)))
        }
    }
    
    /// Generic GET request
    /// - Parameters:
    ///   - endpoint: API endpoint
    ///   - queryParams: Query parameters (Codable object)
    ///   - responseType: Response type
    ///   - completion: Completion callback
    public func get<T: Codable, R: Codable & Sendable>(
        baseURL: String? = nil,
        timeoutInterval: TimeInterval? = nil,
        endpoint: String,
        queryParams: T? = nil,
        responseType: R.Type,
        completion: @escaping @Sendable (Result<R, NetworkError>) -> Void
    ) {
        do {
            var configuration = try createDefaultConfiguration()
            if let timeoutInterval = timeoutInterval {
                configuration.timeoutInterval = timeoutInterval
            }
            let request = Request(configuration: configuration)
            
            // Convert Codable object to dictionary
            let parameters: [String: Any]?
            if let queryParams = queryParams {
                parameters = queryParams.toDictionary()
            } else {
                parameters = nil
            }
            
            request.get(
                url: buildURL(endpoint: endpoint, base: baseURL),
                parameters: parameters,
                responseType: responseType,
                completion: completion
            )
        } catch {
            completion(.failure(error as? NetworkError ?? .networkError(error)))
        }
    }
}

extension NetworkManager {
    
    public func createQuote(_ quote: QuotesRequest, completion: @escaping @Sendable (Result<QuotesResponse, NetworkError>) -> Void) {
        if let provider = seelWidgetSDK.hostProvider {
            createQuote(quote, through: provider, completion: completion)
            return
        }
        post(
            timeoutInterval: NetworkManager.quoteTimeout,
            endpoint: "/v1/ecommerce/quotes",
            requestBody: quote,
            responseType: QuotesResponse.self
        ) { result in
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }
    
    private func createQuote(
        _ quote: QuotesRequest,
        through provider: SeelHostProvider,
        completion: @escaping @Sendable (Result<QuotesResponse, NetworkError>) -> Void
    ) {
        // Same body code as key mode (Request.request), so the two modes send the same JSON.
        guard let parameters = quote.toDictionary(),
              let body = try? JSONSerialization.data(withJSONObject: parameters) else {
            let error = NSError(domain: "NetworkManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to convert request body to dictionary"])
            DispatchQueue.main.async { completion(.failure(.networkError(error))) }
            return
        }
        let request = SeelHostRequest(operation: .quote, path: "/v1/ecommerce/quotes", body: body, apiVersion: Constants.version)
        let call = HostProviderCall<QuotesResponse>(completion: completion)
        call.armDeadline(after: providerQuoteTimeout)
        provider.send(request) { result in
            Task { @MainActor in call.receive(result) }
        }
    }
    
    public func createEvents(_ event: EventsRequest, completion: @escaping @Sendable (Result<EventsResponse, NetworkError>) -> Void) {
        if let provider = seelWidgetSDK.hostProvider {
            createEvents(event, through: provider, completion: completion)
            return
        }
        post(
            baseURL: logBaseURL,
            timeoutInterval: NetworkManager.eventTimeout,
            endpoint: "/v1/ecommerce/events",
            requestBody: event,
            responseType: EventsResponse.self
        ) { result in
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    private func createEvents(
        _ event: EventsRequest,
        through provider: SeelHostProvider,
        completion: @escaping @Sendable (Result<EventsResponse, NetworkError>) -> Void
    ) {
        guard let request = hostRequest(operation: .event, path: "/v1/ecommerce/events", body: event) else {
            let error = NSError(domain: "NetworkManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to convert request body to dictionary"])
            DispatchQueue.main.async { completion(.failure(.networkError(error))) }
            return
        }
        let call = HostProviderCall<EventsResponse>(completion: completion)
        call.armDeadline(after: providerEventTimeout)
        provider.send(request) { result in
            Task { @MainActor in call.receive(result) }
        }
    }

    // Same dictionary + JSONSerialization path as key mode (Request.request), so both modes send the same JSON.
    private func hostRequest<Body: Codable>(operation: SeelHostOperation, path: String, body: Body) -> SeelHostRequest? {
        guard let parameters = body.toDictionary(),
              let data = try? JSONSerialization.data(withJSONObject: parameters) else { return nil }
        return SeelHostRequest(operation: operation, path: path, body: data, apiVersion: Constants.version)
    }
    
    /// POST /v1/ecommerce/user-configs/{user_id}
    /// Fire-and-forget: logs result but does not surface it to the caller.
    public func postUserConfig(merchantID: String, userID: String, optedOut: Bool) {
        let body = UserConfigRequest(merchantID: merchantID, optedOut: optedOut)
        if let provider = seelWidgetSDK.hostProvider {
            postUserConfig(body, userID: userID, through: provider)
            return
        }
        do {
            var configuration = try createDefaultConfiguration()
            configuration.timeoutInterval = NetworkManager.eventTimeout
            let request = Request(configuration: configuration)
            guard let parameters = body.toDictionary() else { return }
            let url = buildURL(endpoint: "/v1/ecommerce/user-configs/\(userID)")

            request.requestData(url: url, method: .POST, parameters: parameters) { result in
                DispatchQueue.main.async {
                    guard SeelWidgetSDK.shared.environment != .production else { return }
                    switch result {
                    case .success(let data):
                        let json = String(data: data, encoding: .utf8) ?? "(empty)"
                        print("[SeelWidgetSDK] postUserConfig response => \(json)")
                    case .failure(let error):
                        print("[SeelWidgetSDK] postUserConfig failed => \(error)")
                    }
                }
            }
        } catch {
            if SeelWidgetSDK.shared.environment != .production {
                print("[SeelWidgetSDK] postUserConfig config error => \(error)")
            }
        }
    }

    private func postUserConfig(_ body: UserConfigRequest, userID: String, through provider: SeelHostProvider) {
        // Contract s2: only RFC 3986 unreserved characters stay literal, so "/", "?" and "#" in an id cannot change the path.
        let unreserved = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        guard let encodedID = userID.addingPercentEncoding(withAllowedCharacters: unreserved),
              let request = hostRequest(operation: .userConfig, path: "/v1/ecommerce/user-configs/\(encodedID)", body: body) else {
            NetworkManager.logUserConfig("postUserConfig config error => request could not be built")
            return
        }
        let observe = userConfigOutcomeObserver
        // Key mode returns the raw bytes of any 2xx without decoding, so the body must not decide success here.
        let call = HostProviderCall<IgnoredResponse>(decode: { _ in IgnoredResponse() }, completion: { result in
            Task { @MainActor in
                switch result {
                case .success:
                    NetworkManager.logUserConfig("postUserConfig response => (via host provider)")
                    observe?(true)
                case .failure(let error):
                    NetworkManager.logUserConfig("postUserConfig failed => \(error)")
                    observe?(false)
                }
            }
        })
        call.armDeadline(after: providerEventTimeout)
        provider.send(request) { result in
            Task { @MainActor in call.receive(result) }
        }
    }

    private static func logUserConfig(_ message: String) {
        guard SeelWidgetSDK.shared.environment != .production else { return }
        print("[SeelWidgetSDK] \(message)")
    }
    
}

private struct IgnoredResponse: Decodable, Sendable {}

@MainActor
private final class HostProviderCall<Response: Decodable & Sendable> {
    private var settled = false
    private var deadline: DispatchWorkItem?
    private let decode: @Sendable (Data) throws -> Response
    // Cleared on settle: a provider that keeps its unanswered callback must not keep the integrator's closure alive.
    private var completion: (@Sendable (Result<Response, NetworkError>) -> Void)?

    init(decode: @escaping @Sendable (Data) throws -> Response = { try JSONDecoder().decode(Response.self, from: $0) },
         completion: @escaping @Sendable (Result<Response, NetworkError>) -> Void) {
        self.decode = decode
        self.completion = completion
    }

    // Strong self on purpose: a provider that drops its completion must still hit the deadline.
    func armDeadline(after seconds: TimeInterval) {
        let item = DispatchWorkItem {
            Task { @MainActor in
                self.settle(.failure(.networkError(URLError(.timedOut))))
            }
        }
        deadline = item
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    func receive(_ result: Result<SeelHostResponse, Error>) {
        guard !settled else { return }
        switch result {
        case .failure(let error):
            settle(.failure(.networkError(error)))
        case .success(let response):
            guard (200...299).contains(response.statusCode) else {
                settle(.failure(.serverError(response.statusCode)))
                return
            }
            do {
                settle(.success(try decode(response.body)))
            } catch {
                settle(.failure(.decodingError(error)))
            }
        }
    }

    private func settle(_ result: Result<Response, NetworkError>) {
        guard !settled, let completion = completion else { return }
        settled = true
        self.completion = nil
        deadline?.cancel()
        deadline = nil
        completion(result)
    }
}
