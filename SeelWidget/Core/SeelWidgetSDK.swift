import Foundation

// MARK: - Environment Enum
public enum SeelEnvironment: String {
    case development = "development"
    case production = "production"
}

@MainActor
public class SeelWidgetSDK {
    
    // MARK: - Singleton Instance
    public static let shared = SeelWidgetSDK()
    
    // MARK: - Properties
    private var _apiKey: String?
    private var _provider: SeelHostProvider?
    private var _environment: SeelEnvironment = .production
    
    // MARK: - Public Methods
    
    /// Configure SeelWidgetSDK with a host provider that forwards Seel calls through the host's own backend.
    /// The SDK then holds no Seel API key. Replaces any earlier key or provider.
    /// - Parameters:
    ///   - provider: Host object that sends each request to the host backend
    ///   - environment: Environment (optional, defaults to production); in provider mode the host backend picks the Seel environment
    public func configure(provider: SeelHostProvider, environment: SeelEnvironment = .production) {
        self._provider = provider
        self._apiKey = nil
        self._environment = environment
    }

    /// Configure SeelWidgetSDK with an API key. Replaces any earlier provider.
    /// - Parameters:
    ///   - apiKey: API key
    ///   - environment: Environment (optional, defaults to production)
    @available(*, deprecated, message: "Ship the Seel API key on your server: use configure(provider:environment:)")
    public func configure(apiKey: String, environment: SeelEnvironment = .production) {
        self._apiKey = apiKey
        self._provider = nil
        self._environment = environment
    }
    
    /// Get current API Key
    public var apiKey: String? {
        return _apiKey
    }
    
    /// Get current environment
    public var environment: SeelEnvironment {
        return _environment
    }
    
    var hostProvider: SeelHostProvider? {
        return _provider
    }
    
    /// Check if configured (a host provider is set, or the apiKey is non-nil and non-empty)
    public var isConfigured: Bool {
        if _provider != nil { return true }
        guard let key = _apiKey else { return false }
        return !key.isEmpty
    }
    
    public func createEvents(_ event: EventsRequest, completion: @escaping @Sendable (Result<EventsResponse, NetworkError>) -> Void) {
        var _event = event
        _event.eventID = UUID().uuidString
        NetworkManager.shared.createEvents(_event, completion: completion)
    }
}
