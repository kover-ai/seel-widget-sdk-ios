import Foundation

/// Sends every Seel call the SDK makes through the host app, so the Seel API key stays on the host's server.
///
/// The SDK calls `send` on the main actor. `completion` may be called from any thread, exactly once; the
/// SDK hops to the main actor before it touches views or integrator callbacks. The host backend must add
/// `X-Seel-Api-Key` and relay Seel's status code and raw body unchanged.
@MainActor
public protocol SeelHostProvider: AnyObject {
    func send(_ request: SeelHostRequest, completion: @escaping @Sendable (Result<SeelHostResponse, Error>) -> Void)
}

/// Which Seel call a request is. A struct, not an enum, so a call added later does not break exhaustive switches.
public struct SeelHostOperation: RawRepresentable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let quote = SeelHostOperation(rawValue: "quote")
    public static let event = SeelHostOperation(rawValue: "event")
    public static let userConfig = SeelHostOperation(rawValue: "user_config")
}

/// The call the host forwards to Seel: the path has no host, and the body is the JSON the SDK would send itself.
public struct SeelHostRequest: Sendable {
    public let operation: SeelHostOperation
    public let path: String
    public let body: Data
    public let apiVersion: String

    public init(operation: SeelHostOperation, path: String, body: Data, apiVersion: String) {
        self.operation = operation
        self.path = path
        self.body = body
        self.apiVersion = apiVersion
    }
}

/// Seel's HTTP status code and raw body, relayed unchanged by the host backend.
public struct SeelHostResponse: Sendable {
    public let statusCode: Int
    public let body: Data

    public init(statusCode: Int, body: Data) {
        self.statusCode = statusCode
        self.body = body
    }
}
