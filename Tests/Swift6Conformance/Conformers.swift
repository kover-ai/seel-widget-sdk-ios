import Foundation

// Not part of any SwiftPM target: compiled by hand to prove both isolation styles conform under Swift 6.
@MainActor
final class MainActorConformer: SeelHostProvider {
    private(set) var seen: [SeelHostRequest] = []

    func send(_ request: SeelHostRequest, completion: @escaping @Sendable (Result<SeelHostResponse, Error>) -> Void) {
        seen.append(request)
        completion(.success(SeelHostResponse(statusCode: 200, body: Data())))
    }
}

final class PlainConformer: SeelHostProvider {
    func send(_ request: SeelHostRequest, completion: @escaping @Sendable (Result<SeelHostResponse, Error>) -> Void) {
        DispatchQueue.global().async {
            completion(.failure(URLError(.notConnectedToInternet)))
        }
    }
}
